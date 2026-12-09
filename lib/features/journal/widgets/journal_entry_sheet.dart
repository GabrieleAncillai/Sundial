import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:uuid/uuid.dart';

import '../../../core/i18n/date_labels.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../models/journal_entry.dart';
import '../../../state/providers.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_typography.dart';
import '../../tags/widgets/tag_avatar.dart';

enum JournalSheetResult { saved, deleted }

Future<JournalSheetResult?> showJournalEntrySheet(
  BuildContext context, {
  JournalEntry? entry,
  LocalDate? initialDate,
  String initialTitle = '',
}) => showAppSheet<JournalSheetResult>(
  context: context,
  builder: (_) => JournalEntrySheet(entry: entry, initialDate: initialDate, initialTitle: initialTitle),
);

class JournalEntrySheet extends ConsumerStatefulWidget {
  const JournalEntrySheet({super.key, this.entry, this.initialDate, this.initialTitle = ''});

  final JournalEntry? entry;
  final LocalDate? initialDate;
  final String initialTitle;

  @override
  ConsumerState<JournalEntrySheet> createState() => _JournalEntrySheetState();
}

class _JournalEntrySheetState extends ConsumerState<JournalEntrySheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _body;
  late final TextEditingController _place;
  late final TextEditingController _amount;
  late final TextEditingController _currency;
  late LocalDate _date;
  String? _spaceId;
  late Set<String> _tagIds;
  bool _saving = false;
  bool _currencyReady = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final entry = widget.entry;
    _title = TextEditingController(text: entry?.title ?? widget.initialTitle);
    _body = TextEditingController(text: entry?.body ?? '');
    _place = TextEditingController(text: entry?.place ?? '');
    _amount = TextEditingController(text: _amountText(entry?.amount));
    _currency = TextEditingController(text: entry?.currency ?? '');
    _spaceId = entry?.spaceId;
    _tagIds = {...?entry?.tagIds};
    final today = localDateAt(ref.read(nowProvider), ref.read(deviceTimeZoneProvider));
    _date = entry?.date ?? widget.initialDate ?? today;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_currencyReady || widget.entry != null) return;
    _currencyReady = true;
    final symbol = NumberFormat.simpleCurrency(locale: Localizations.localeOf(context).toLanguageTag())
        .currencySymbol;
    if (symbol.isNotEmpty) _currency.text = symbol;
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _place.dispose();
    _amount.dispose();
    _currency.dispose();
    super.dispose();
  }

  static String _amountText(double? value) {
    if (value == null) return '';
    if (value == value.roundToDouble()) return value.toInt().toString();
    return value.toStringAsFixed(2);
  }

  static double? parseJournalAmount(String raw) {
    final text = raw.trim().replaceAll(',', '.');
    if (text.isEmpty) return null;
    final value = double.tryParse(text);
    if (value == null || !value.isFinite || value < 0) return null;
    return value;
  }

  bool _tagApplies(Tag tag) => _spaceId == null || tag.appliesTo(_spaceId!);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    final spaces = ref.watch(spacesProvider).value ?? fallbackSpaces;
    final tags = ref.watch(tagsProvider).value ?? const <Tag>[];
    final availableTags = tags.where(_tagApplies).toList();
    final selectedSpace = spaces.where((space) => space.id == _spaceId).firstOrNull;
    final today = localDateAt(ref.read(nowProvider), ref.read(deviceTimeZoneProvider));
    final yesterday = today.addDays(-1);

    return AppSheet(
      title: widget.entry == null ? l10n.journalAddMemory : l10n.journalEditMemory,
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _title,
                autofocus: widget.entry == null,
                minLines: 1,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(hintText: l10n.journalMemoryTitle),
                validator: (value) =>
                    value == null || value.trim().isEmpty ? l10n.journalTitleRequired : null,
              ),
              const SizedBox(height: 14),
              SundialDateField(
                label: l10n.journalDate,
                valueLabel: formatFullDate(context, _date.toDateTime()),
                onTap: _pickDate,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  ActionChip(
                    label: Text(l10n.journalTodayQuick),
                    onPressed: () => setState(() => _date = today),
                  ),
                  ActionChip(
                    label: Text(l10n.journalYesterdayQuick),
                    onPressed: () => setState(() => _date = yesterday),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SundialSelectField(
                label: l10n.space,
                valueLabel: selectedSpace?.name ?? l10n.journalNoSpace,
                leading: const Icon(Icons.space_dashboard_outlined),
                onTap: () => _pickSpace(spaces, tags),
              ),
              const SizedBox(height: 14),
              Text(l10n.journalDetails, style: SundialType.label(12.5, color: c.textSecondary)),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _amount,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(labelText: l10n.journalAmount),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) return null;
                        return parseJournalAmount(value) == null ? l10n.journalAmountInvalid : null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 84,
                    child: TextFormField(
                      controller: _currency,
                      textCapitalization: TextCapitalization.characters,
                      textAlign: TextAlign.center,
                      decoration: InputDecoration(labelText: l10n.journalCurrency),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SundialTextField(
                label: l10n.journalPlace,
                controller: _place,
                hintText: l10n.journalPlaceHint,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _body,
                minLines: 2,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(labelText: l10n.journalNotes),
              ),
              if (availableTags.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(l10n.journalTags, style: SundialType.label(12.5, color: c.textSecondary)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 7,
                  runSpacing: 6,
                  children: [
                    for (final tag in availableTags)
                      FilterChip(
                        label: Text(tag.name),
                        selected: _tagIds.contains(tag.id),
                        showCheckmark: false,
                        avatar: TagAvatar(icon: tag.icon, colorValue: tag.colorValue),
                        onSelected: (selected) => setState(() {
                          if (selected) {
                            _tagIds.add(tag.id);
                          } else {
                            _tagIds.remove(tag.id);
                          }
                        }),
                      ),
                  ],
                ),
              ],
              if (_error != null) ...[const SizedBox(height: 12), SundialNotice(text: _error!)],
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.check, size: 18),
                label: Text(widget.entry == null ? l10n.journalQuickAdd : l10n.saveChanges),
              ),
              if (widget.entry != null) ...[
                const SizedBox(height: 4),
                TextButton.icon(
                  onPressed: _saving ? null : _delete,
                  icon: Icon(Icons.delete_outline, size: 18, color: c.danger),
                  label: Text(l10n.delete, style: SundialType.body(13, color: c.danger)),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.toDateTime(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() => _date = LocalDate.fromDateTime(picked));
  }

  Future<void> _pickSpace(List<Space> spaces, List<Tag> tags) async {
    final l10n = context.l10n;
    final picked = await showSundialSelectSheet<String>(
      context: context,
      title: l10n.space,
      selected: _spaceId ?? '',
      options: [
        SundialSelectOption(value: '', label: l10n.journalNoSpace),
        for (final space in spaces)
          SundialSelectOption(
            value: space.id,
            label: space.name,
            leading: Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(color: Color(space.colorValue), shape: BoxShape.circle),
            ),
          ),
      ],
    );
    if (picked == null || !mounted) return;
    setState(() {
      _spaceId = picked.isEmpty ? null : picked;
      _tagIds.removeWhere((id) {
        final tag = tags.where((item) => item.id == id).firstOrNull;
        return tag != null && !_tagApplies(tag);
      });
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final amount = parseJournalAmount(_amount.text);
    final now = DateTime.now().toUtc();
    final entry = JournalEntry(
      id: widget.entry?.id ?? const Uuid().v4(),
      spaceId: _spaceId,
      date: _date,
      title: _title.text.trim(),
      body: _body.text.trim(),
      place: _place.text.trim(),
      amount: amount,
      currency: amount == null ? '' : _currency.text.trim(),
      tagIds: _tagIds,
      createdAt: widget.entry?.createdAt ?? now,
      updatedAt: now,
    );
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(repositoryProvider)
          .saveJournalEntry(entry, removedTagIds: widget.entry?.tagIds.difference(_tagIds));
      if (mounted) Navigator.of(context).pop(JournalSheetResult.saved);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = context.l10n.journalCouldNotSave('$error');
      });
    }
  }

  Future<void> _delete() async {
    final entry = widget.entry;
    if (entry == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.l10n.journalDeleteQuestion),
        content: Text(context.l10n.journalDeleteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(context.l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(repositoryProvider).deleteJournalEntry(entry.id);
      if (mounted) Navigator.of(context).pop(JournalSheetResult.deleted);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = context.l10n.journalCouldNotDelete('$error');
      });
    }
  }
}
