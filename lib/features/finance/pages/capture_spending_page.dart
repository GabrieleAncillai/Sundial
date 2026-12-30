import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute, debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:uuid/uuid.dart';

import '../../../core/i18n/date_labels.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/sound/sound_service.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../models/finance.dart';
import '../../../state/providers.dart';
import '../../../state/settings_controller.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_radii.dart';
import '../../../theme/app_typography.dart';
import '../capture/receipt_image_processor.dart';
import '../capture/receipt_ocr_service.dart';
import '../capture/receipt_store.dart';
import '../widgets/account_visuals.dart';
import '../widgets/currency_amount_field.dart';

/// Returns the bytes of a picked photo, or null when the user cancelled.
typedef ReceiptPhotoPicker = Future<Uint8List?> Function({required bool camera});

/// Turns a receipt image file into plain text. Abstracted so the review screen
/// can be tested without a camera or the native OCR platform channel.
abstract class ReceiptTextReader {
  Future<ReceiptOcrResult?> read(File image);
}

class PaddleReceiptTextReader implements ReceiptTextReader {
  const PaddleReceiptTextReader();

  @override
  Future<ReceiptOcrResult?> read(File image) => ReceiptOcrService().recognize(image);
}

Future<Uint8List?> pickReceiptPhoto({required bool camera}) async {
  final picker = ImagePicker();
  final picked = await picker.pickImage(
    source: camera ? ImageSource.camera : ImageSource.gallery,
    maxWidth: 3000,
  );
  if (picked == null) return null;
  return picked.readAsBytes();
}

/// F-07 + F-08: pick a photo, read it on device, review, save.
///
/// Nothing is saved without a tap, every field stays editable, and a failed
/// read keeps the photo and the fields that did parse (spec §7).
class CaptureSpendingPage extends ConsumerStatefulWidget {
  const CaptureSpendingPage({
    super.key,
    this.photoPicker = pickReceiptPhoto,
    this.textReader = const PaddleReceiptTextReader(),
    this.receiptStore,
  });

  final ReceiptPhotoPicker photoPicker;
  final ReceiptTextReader textReader;
  final ReceiptStore? receiptStore;

  @override
  ConsumerState<CaptureSpendingPage> createState() => _CaptureSpendingPageState();
}

class _CaptureSpendingPageState extends ConsumerState<CaptureSpendingPage> {
  final _amount = TextEditingController();
  final _merchant = TextEditingController();
  final _note = TextEditingController();

  ReceiptStore get _store => widget.receiptStore ?? ReceiptStore();

  /// The real reader needs Android; a custom reader (tests) is always tried.
  bool get _canRead => widget.textReader is! PaddleReceiptTextReader || ReceiptOcrService.isSupported;

  Uint8List? _photo;
  String? _receiptId;
  LocalDate? _date;
  String? _accountId;
  String? _categoryId;
  bool _busy = false;
  bool _reviewing = false;
  bool _saving = false;
  String? _notice;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    _date = localDateAt(ref.read(nowProvider), ref.read(deviceTimeZoneProvider));
    unawaited(ref.read(financeRepositoryProvider).ensureDefaults().catchError((Object _) {}));
  }

  @override
  void dispose() {
    _amount.dispose();
    _merchant.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto({required bool camera}) async {
    final l10n = context.l10n;
    Uint8List? bytes;
    try {
      bytes = await widget.photoPicker(camera: camera);
    } catch (_) {
      if (!mounted) return;
      setState(() => _notice = camera ? l10n.financeCaptureNoCamera : l10n.financeCaptureImageFailed);
      return;
    }
    if (bytes == null || !mounted) return;
    await _process(bytes);
  }

  Future<void> _process(Uint8List bytes) async {
    final l10n = context.l10n;
    setState(() {
      _busy = true;
      _notice = null;
      _saveError = null;
      _photo = bytes;
      _receiptId = null;
      _reviewing = true;
    });

    // Store a capped colour JPEG rather than the raw camera file, so big
    // photos fit the media store's byte limit and still travel in backup/sync.
    Uint8List storedBytes;
    try {
      storedBytes = await compute(prepareReceiptForStorageTask, bytes);
    } on Object {
      storedBytes = bytes;
    }

    String? receiptId;
    try {
      receiptId = await _store.save(storedBytes);
      // The receipt store keeps the photo for this device; the media cache is
      // what backup and LAN sync carry. Both ids are the SHA-256 of the bytes.
      // Best-effort: a cache refusal never blocks saving the transaction.
      await ref.read(databaseProvider).cacheMediaBytes(storedBytes);
    } catch (_) {
      receiptId = null;
    }

    String? text;
    if (_canRead) {
      try {
        final prepared = await compute(prepareReceiptImageTask, bytes);
        final temp = await Directory.systemTemp.createTemp('sundial_receipt_');
        try {
          final file = File('${temp.path}/receipt.jpg');
          await file.writeAsBytes(prepared, flush: true);
          final result = await widget.textReader.read(file);
          text = result?.text;
        } finally {
          try {
            await temp.delete(recursive: true);
          } catch (_) {
            // A leftover temp file is harmless; never fail the flow for it.
          }
        }
      } catch (error) {
        // The engine failed on a supported platform; the read is lost, but the
        // photo is already kept. Log the cause for logcat and fall through to
        // the read-failure notice instead of claiming the platform is wrong.
        debugPrint('Receipt read failed: $error');
        text = null;
      }
    }

    if (!mounted) return;
    final accounts = ref.read(financeAccountsProvider).value ?? const <FinanceAccount>[];
    final defaultCurrency = accounts.isEmpty
        ? ref.read(settingsProvider).financeDisplayCurrency
        : accounts.first.currency;
    ParsedReceipt? parsed;
    if (text != null && text.trim().isNotEmpty) {
      parsed = parseReceipt(text, defaultCurrency: defaultCurrency);
    }

    if (!mounted) return;
    setState(() {
      _receiptId = receiptId;
      _busy = false;
      if (parsed != null) {
        _merchant.text = parsed.merchant ?? '';
        final parsedDate = parsed.date;
        if (parsedDate != null) _date = parsedDate;
        final wanted = parsed.currency;
        if (wanted != null) {
          for (final account in accounts) {
            if (account.currency == wanted) {
              _accountId = account.id;
              break;
            }
          }
        }
      }
      if (_accountId == null && accounts.isNotEmpty) _accountId = accounts.first.id;
      if (parsed != null) {
        final total = parsed.totalMinor;
        final currency = parsed.currency;
        if (total != null && currency != null) {
          final raw = Money(total, currency).format(withCode: false);
          final targetCurrency = _currencyForAccount(accounts, _accountId);
          // The review field speaks the selected account's currency; keep the
          // OCR figure in that asset's exponent when they differ.
          _amount.text = targetCurrency == null
              ? raw
              : reformatCurrencyAmount(raw, fromCurrency: currency, toCurrency: targetCurrency);
        }
      }
      if (!_canRead) {
        _notice = l10n.financeCaptureUnavailable;
      } else if (text == null) {
        _notice = l10n.financeCaptureReadFailed;
      } else if (parsed?.totalMinor == null) {
        _notice = l10n.financeCaptureFailed;
      }
    });
  }

  String? _currencyForAccount(List<FinanceAccount> accounts, String? accountId) {
    for (final account in accounts) {
      if (account.id == accountId) return account.currency;
    }
    return null;
  }

  void _startManual() {
    final accounts = ref.read(financeAccountsProvider).value ?? const <FinanceAccount>[];
    setState(() {
      _reviewing = true;
      _notice = null;
      _saveError = null;
      _photo = null;
      _receiptId = null;
      _accountId ??= accounts.isNotEmpty ? accounts.first.id : null;
    });
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    final accounts = ref.read(financeAccountsProvider).value ?? const <FinanceAccount>[];
    FinanceAccount? account;
    for (final item in accounts) {
      if (item.id == _accountId) {
        account = item;
        break;
      }
    }
    final date = _date;
    if (account == null || date == null) return;

    int amountMinor;
    try {
      amountMinor = Money.parse(_amount.text, currency: account.currency).minor;
    } on FormatException {
      setState(() => _saveError = l10n.financeCaptureAmountRequired);
      playUiSound(context, UiSound.error);
      return;
    }
    if (amountMinor <= 0) {
      setState(() => _saveError = l10n.financeCaptureAmountRequired);
      playUiSound(context, UiSound.error);
      return;
    }

    setState(() {
      _saving = true;
      _saveError = null;
    });
    final settings = ref.read(settingsProvider);
    final now = DateTime.now().toUtc();

    FxSnapshot? fx;
    if (settings.financeFxEnabled &&
        settings.onlineEnabled &&
        account.currency != settings.financeDisplayCurrency) {
      try {
        final resolution = await ref
            .read(fxRateServiceProvider)
            .resolve(
              base: account.currency,
              quote: settings.financeDisplayCurrency,
              date: date,
              allowNetwork: true,
            );
        if (resolution != null) {
          final converted = ExchangeRate.parse(
            resolution.rateText,
          ).convert(amountMinor, fromCurrency: account.currency, toCurrency: settings.financeDisplayCurrency);
          fx = FxSnapshot(
            rateText: resolution.rateText,
            rateDate: resolution.actualDate,
            source: resolution.source,
            convertedMinor: converted,
            displayCurrency: settings.financeDisplayCurrency,
          );
        }
      } catch (_) {
        // A receipt without a rate still saves; the snapshot stays null.
      }
    }

    final transaction = FinanceTransaction(
      id: const Uuid().v4(),
      accountId: account.id,
      date: date,
      direction: FinanceDirection.expense,
      amountMinor: amountMinor,
      currency: account.currency,
      categoryId: _categoryId,
      payee: _merchant.text.trim(),
      notes: _note.text.trim(),
      attachmentMediaId: _receiptId,
      fx: fx,
      createdAt: now,
      updatedAt: now,
    );
    try {
      await ref.read(financeRepositoryProvider).saveTransaction(transaction);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveError = l10n.financeCouldNotSave('$error');
      });
      playUiSound(context, UiSound.error);
      return;
    }
    if (!mounted) return;
    playUiSound(context, UiSound.confirm);
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final accounts = ref.watch(financeAccountsProvider).value ?? const <FinanceAccount>[];
    final categories = ref.watch(financeCategoriesProvider).value ?? const <FinanceCategory>[];
    final expenseCategories = [
      for (final category in categories)
        if (category.direction == FinanceDirection.expense) category,
    ];
    FinanceAccount? selected;
    for (final account in accounts) {
      if (account.id == _accountId) {
        selected = account;
        break;
      }
    }
    String? categoryName;
    for (final category in expenseCategories) {
      if (category.id == _categoryId) categoryName = category.name;
    }
    return SundialPage(
      title: l10n.financeCapture,
      child: _reviewing
          ? _reviewBody(context, l10n, accounts, selected, expenseCategories, categoryName)
          : _pickerBody(context, l10n),
    );
  }

  Widget _pickerBody(BuildContext context, AppLocalizations l10n) {
    final c = context.mc;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        SoftCard(
          padding: const EdgeInsets.fromLTRB(18, 22, 18, 22),
          child: Column(
            children: [
              Icon(Icons.receipt_long_outlined, size: 40, color: c.accent),
              const SizedBox(height: 10),
              if (_busy) ...[
                const CircularProgressIndicator(),
                const SizedBox(height: 12),
                Text(l10n.financeCaptureProcessing, style: SundialType.body(13, color: c.textSecondary)),
              ] else ...[
                if (!_canRead) ...[
                  Text(
                    l10n.financeCaptureUnavailable,
                    textAlign: TextAlign.center,
                    style: SundialType.body(12.5, color: c.textTertiary),
                  ),
                  const SizedBox(height: 14),
                ],
                FilledButton.icon(
                  key: const ValueKey('financeCaptureTakePhoto'),
                  onPressed: () => _pickPhoto(camera: true),
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: Text(l10n.financeCaptureTakePhoto),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  key: const ValueKey('financeCaptureChooseImage'),
                  onPressed: () => _pickPhoto(camera: false),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: Text(l10n.financeCaptureChooseImage),
                ),
                const SizedBox(height: 6),
                TextButton(
                  key: const ValueKey('financeCaptureManual'),
                  onPressed: _startManual,
                  child: Text(l10n.financeCaptureEnterManually),
                ),
              ],
            ],
          ),
        ),
        if (_notice != null) ...[const SizedBox(height: 12), SundialNotice(text: _notice!)],
      ],
    );
  }

  Widget _reviewBody(
    BuildContext context,
    AppLocalizations l10n,
    List<FinanceAccount> accounts,
    FinanceAccount? selected,
    List<FinanceCategory> categories,
    String? categoryName,
  ) {
    final c = context.mc;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        if (_photo != null) ...[
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(SundialRadii.sm),
                child: Image.memory(_photo!, width: 54, height: 68, fit: BoxFit.cover),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _receiptId == null ? l10n.financeCaptureReceiptKept : l10n.financeCaptureReceipt,
                  style: SundialType.body(12.5, color: c.textSecondary),
                ),
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _reviewing = false;
                        _notice = null;
                        _saveError = null;
                      }),
                child: Text(l10n.financeCaptureRetake),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        if (_busy) ...[
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 18),
            child: Center(child: CircularProgressIndicator()),
          ),
          Text(
            l10n.financeCaptureProcessing,
            textAlign: TextAlign.center,
            style: SundialType.body(13, color: c.textSecondary),
          ),
          const SizedBox(height: 8),
        ],
        if (_notice != null) ...[SundialNotice(text: _notice!), const SizedBox(height: 10)],
        if (accounts.isEmpty) ...[SundialNotice(text: l10n.financeEmptyMessage), const SizedBox(height: 10)],
        CurrencyAmountField(
          key: const ValueKey('financeCaptureAmount'),
          label: l10n.financeCaptureTotal,
          controller: _amount,
          currency: selected?.currency ?? (accounts.isNotEmpty ? accounts.first.currency : 'USD'),
          allowNegative: false,
        ),
        if (_saveError != null) ...[
          const SizedBox(height: 6),
          Text(_saveError!, style: SundialType.body(12, color: c.danger)),
        ],
        const SizedBox(height: 12),
        SundialTextField(
          key: const ValueKey('financeCaptureMerchant'),
          label: l10n.financeCaptureMerchant,
          controller: _merchant,
          textCapitalization: TextCapitalization.sentences,
        ),
        const SizedBox(height: 12),
        SundialDateField(
          label: l10n.financeCaptureDate,
          valueLabel: _date == null ? '—' : formatFullDate(context, _date!.toDateTime()),
          onTap: _pickDate,
        ),
        const SizedBox(height: 12),
        SundialSelectField(
          label: l10n.financeCaptureAccount,
          valueLabel: selected == null
              ? l10n.financeCaptureAccount
              : '${selected.name} · ${selected.currency}',
          leading: selected == null ? null : FinanceAccountAvatar(kind: selected.kind, size: 22),
          onTap: accounts.isEmpty ? () {} : () => _pickAccount(accounts),
        ),
        if (selected != null) ...[
          const SizedBox(height: 4),
          Text(selected.currency, style: SundialType.body(11.5, color: c.textTertiary)),
        ],
        const SizedBox(height: 12),
        SundialSelectField(
          label: l10n.financeCaptureCategory,
          valueLabel: categoryName ?? l10n.financeCategoryNone,
          leading: const Icon(Icons.category_outlined),
          onTap: () => _pickCategory(categories),
        ),
        const SizedBox(height: 12),
        SundialTextField(
          key: const ValueKey('financeCaptureNote'),
          label: l10n.financeCaptureNote,
          controller: _note,
          textCapitalization: TextCapitalization.sentences,
        ),
        const SizedBox(height: 20),
        FilledButton(
          key: const ValueKey('financeCaptureSave'),
          onPressed: _saving || _busy || selected == null ? null : _save,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: _saving
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(l10n.financeCaptureSave),
          ),
        ),
      ],
    );
  }

  Future<void> _pickDate() async {
    final initial = _date ?? localDateAt(ref.read(nowProvider), ref.read(deviceTimeZoneProvider));
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.toDateTime(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() => _date = LocalDate.fromDateTime(picked));
  }

  Future<void> _pickAccount(List<FinanceAccount> accounts) async {
    final l10n = context.l10n;
    final picked = await showSundialSelectSheet<String>(
      context: context,
      title: l10n.financeCaptureAccount,
      selected: _accountId ?? '',
      options: [
        for (final account in accounts)
          SundialSelectOption(value: account.id, label: '${account.name} · ${account.currency}'),
      ],
    );
    if (picked == null || !mounted) return;
    setState(() => _accountId = picked);
  }

  Future<void> _pickCategory(List<FinanceCategory> categories) async {
    final l10n = context.l10n;
    final picked = await showSundialSelectSheet<String>(
      context: context,
      title: l10n.financeCaptureCategory,
      selected: _categoryId ?? '',
      options: [
        SundialSelectOption(value: '', label: l10n.financeCategoryNone),
        for (final category in categories) SundialSelectOption(value: category.id, label: category.name),
      ],
    );
    if (picked == null || !mounted) return;
    setState(() => _categoryId = picked.isEmpty ? null : picked);
  }
}
