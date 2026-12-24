import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:uuid/uuid.dart';

import '../../../core/i18n/date_labels.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../models/journal_entry.dart';
import '../../../state/providers.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_radii.dart';
import '../../../theme/app_typography.dart';
import '../../media/journal_images.dart';
import '../../tags/widgets/tag_chip.dart';

enum JournalSheetResult { saved, deleted }

Future<JournalSheetResult?> showJournalEntrySheet(
  BuildContext context, {
  JournalEntry? entry,
  LocalDate? initialDate,
  String initialText = '',
}) => showAppSheet<JournalSheetResult>(
  context: context,
  builder: (_) => JournalEntrySheet(entry: entry, initialDate: initialDate, initialText: initialText),
);

class JournalEntrySheet extends ConsumerStatefulWidget {
  const JournalEntrySheet({super.key, this.entry, this.initialDate, this.initialText = ''});

  final JournalEntry? entry;
  final LocalDate? initialDate;
  final String initialText;

  @override
  ConsumerState<JournalEntrySheet> createState() => _JournalEntrySheetState();
}

class _JournalEntrySheetState extends ConsumerState<JournalEntrySheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _text;
  late LocalDate _date;
  late Set<String> _tagIds;
  late List<String> _images;
  final Set<String> _sessionImages = <String>{};
  final Set<String> _removedImages = <String>{};
  bool _saving = false;
  bool _picking = false;
  bool _committed = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final entry = widget.entry;
    _text = TextEditingController(text: entry?.text ?? widget.initialText);
    _tagIds = {...?entry?.tagIds};
    _images = [...?entry?.imagePaths];
    final today = localDateAt(ref.read(nowProvider), ref.read(deviceTimeZoneProvider));
    _date = entry?.date ?? widget.initialDate ?? today;
  }

  @override
  void dispose() {
    _text.dispose();
    // Photos copied for a sheet that was dismissed without saving would
    // otherwise sit in the media folder with no row pointing at them.
    if (!_committed && !_saving) {
      for (final path in _sessionImages) {
        unawaited(deleteJournalImageFile(path));
      }
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    final tags = ref.watch(tagsProvider).value ?? const <Tag>[];
    final today = localDateAt(ref.read(nowProvider), ref.read(deviceTimeZoneProvider));
    final yesterday = today.addDays(-1);

    return PopScope(
      canPop: !_saving,
      child: AppSheet(
        title: widget.entry == null ? l10n.journalAddMemory : l10n.journalEditMemory,
        children: [
          Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _text,
                  autofocus: widget.entry == null,
                  minLines: 3,
                  maxLines: null,
                  keyboardType: TextInputType.multiline,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(hintText: l10n.journalMemoryTitle),
                  validator: (value) =>
                      value == null || value.trim().isEmpty ? l10n.journalTitleRequired : null,
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(l10n.journalPhotos, style: SundialType.label(12.5, color: c.textSecondary)),
                    ),
                    TextButton.icon(
                      onPressed: _picking ? null : _addPhotos,
                      icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
                      label: Text(l10n.journalAddPhoto),
                    ),
                  ],
                ),
                if (_images.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (var index = 0; index < _images.length; index++)
                        _PhotoThumb(
                          path: _images[index],
                          onRemove: () => _removePhoto(index),
                          removeTooltip: l10n.journalRemovePhoto,
                        ),
                    ],
                  ),
                ],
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
                if (tags.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(l10n.journalTags, style: SundialType.label(12.5, color: c.textSecondary)),
                  const SizedBox(height: 7),
                  Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: [
                      for (final tag in tags)
                        TagChip(
                          tag: tag,
                          selected: _tagIds.contains(tag.id),
                          onTap: () => setState(() {
                            if (!_tagIds.remove(tag.id)) _tagIds.add(tag.id);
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
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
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
      ),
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

  Future<void> _addPhotos() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final picked = await pickJournalImages();
      if (!mounted || picked.isEmpty) return;
      final copied = <String>[];
      for (final path in picked) {
        try {
          copied.add(await copyJournalImage(path));
        } on Object {
          if (!mounted) return;
          setState(() => _error = context.l10n.journalPhotoError);
        }
      }
      if (copied.isEmpty || !mounted) return;
      setState(() {
        for (final path in copied) {
          if (_images.contains(path)) continue;
          _images.add(path);
          _sessionImages.add(path);
        }
        _error = null;
      });
    } on Object {
      if (mounted) setState(() => _error = context.l10n.journalPhotoError);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _removePhoto(int index) {
    final path = _images.removeAt(index);
    _removedImages.add(path);
    setState(() {});
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final now = DateTime.now().toUtc();
    final entry = JournalEntry(
      id: widget.entry?.id ?? const Uuid().v4(),
      date: _date,
      text: _text.text.trim(),
      tagIds: _tagIds,
      imagePaths: _images,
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
      _committed = true;
      for (final path in _removedImages) {
        await deleteJournalImageFile(path);
      }
      if (mounted) Navigator.of(context).pop(JournalSheetResult.saved);
    } on Object catch (error) {
      if (!mounted) {
        await _discardSessionImages();
        return;
      }
      setState(() {
        _saving = false;
        _error = context.l10n.journalCouldNotSave('$error');
      });
    }
  }

  Future<void> _discardSessionImages() async {
    for (final path in _sessionImages) {
      await deleteJournalImageFile(path);
    }
    _sessionImages.clear();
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
      await _discardSessionImages();
      _committed = true;
      if (mounted) Navigator.of(context).pop(JournalSheetResult.deleted);
    } on Object catch (error) {
      if (!mounted) {
        await _discardSessionImages();
        return;
      }
      setState(() {
        _saving = false;
        _error = context.l10n.journalCouldNotDelete('$error');
      });
    }
  }
}

class _PhotoThumb extends StatelessWidget {
  const _PhotoThumb({required this.path, required this.onRemove, required this.removeTooltip});

  final String path;
  final VoidCallback onRemove;
  final String removeTooltip;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final cacheSize = (78 * MediaQuery.devicePixelRatioOf(context)).round();
    return SizedBox(
      width: 78,
      height: 78,
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(SundialRadii.sm),
              child: Image.file(
                File(path),
                fit: BoxFit.cover,
                cacheWidth: cacheSize,
                cacheHeight: cacheSize,
                errorBuilder: (context, error, stackTrace) => Container(
                  color: c.surfaceAlt,
                  child: Icon(Icons.image_not_supported_outlined, size: 20, color: c.textTertiary),
                ),
              ),
            ),
          ),
          Positioned(
            top: 2,
            right: 2,
            child: Material(
              color: c.surface.withValues(alpha: 0.86),
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onRemove,
                child: Tooltip(
                  message: removeTooltip,
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(Icons.close, size: 14, color: c.text),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
