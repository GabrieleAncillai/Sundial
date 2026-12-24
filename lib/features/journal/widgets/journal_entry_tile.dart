import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:sundial_core/sundial_core.dart';

import '../../../core/i18n/date_labels.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../models/journal_entry.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_radii.dart';
import '../../../theme/app_typography.dart';
import '../../../theme/sundial_style.dart';
import '../../tags/widgets/tag_avatar.dart';

/// A memory row. The timeline uses the card form; search and the “on this day”
/// card use the flat form inside their own surface.
class JournalEntryTile extends StatelessWidget {
  const JournalEntryTile({
    super.key,
    required this.entry,
    required this.tags,
    this.onTap,
    this.showDate = false,
    this.flat = false,
  });

  final JournalEntry entry;
  final List<Tag> tags;
  final VoidCallback? onTap;
  final bool showDate;
  final bool flat;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final style = context.style;
    final selectedTags = [
      for (final tag in tags)
        if (entry.tagIds.contains(tag.id)) tag,
    ];
    final hasMeta = selectedTags.isNotEmpty || showDate;
    final content = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: c.accentSoft,
            borderRadius: BorderRadius.circular(SundialRadii.sm),
          ),
          child: Icon(Icons.auto_stories_outlined, size: 20, color: c.accent),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.text.trim(),
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: SundialType.body(14, color: c.text),
              ),
              if (entry.imagePaths.isNotEmpty) ...[
                const SizedBox(height: 8),
                _PhotoStrip(paths: entry.imagePaths),
              ],
              if (hasMeta) ...[
                const SizedBox(height: 7),
                Wrap(
                  spacing: 7,
                  runSpacing: 5,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (showDate)
                      _Meta(
                        icon: Icons.calendar_today_outlined,
                        text: formatFullDate(context, entry.date.toDateTime()),
                        color: c.textTertiary,
                      ),
                    for (final tag in selectedTags.take(4)) _TagPill(tag: tag),
                    if (selectedTags.length > 4)
                      Text(
                        '+${selectedTags.length - 4}',
                        style: SundialType.label(10, color: c.textTertiary),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        if (onTap != null) ...[
          const SizedBox(width: 6),
          Icon(Icons.chevron_right, size: 20, color: c.textTertiary),
        ],
      ],
    );

    if (flat) {
      return Pressable(
        onTap: onTap,
        semanticButton: onTap != null,
        child: Padding(padding: const EdgeInsets.fromLTRB(8, 9, 4, 9), child: content),
      );
    }

    return Pressable(
      onTap: onTap,
      semanticButton: onTap != null,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 11, 10, 11),
        decoration: BoxDecoration(
          color: style.hasSurfaceGradient ? null : c.surface,
          gradient: style.surfaceGradient,
          borderRadius: BorderRadius.circular(SundialRadii.lg),
          border: Border.all(color: style.hasSurfaceGradient ? style.rim : c.border),
          boxShadow: style.hasSurfaceGradient ? style.cardShadows : null,
        ),
        foregroundDecoration: style.hasSurfaceGradient && style.gloss
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(SundialRadii.lg),
                gradient: style.glossGradient,
              )
            : null,
        child: content,
      ),
    );
  }
}

/// The tag footprint used by the list, the picker and the filter row: one
/// 16 px plate and one label size everywhere, so the same tag never changes
/// size between screens.
class _TagPill extends StatelessWidget {
  const _TagPill({required this.tag});

  final Tag tag;

  @override
  Widget build(BuildContext context) {
    final color = Color(tag.colorValue);
    return Container(
      padding: const EdgeInsets.fromLTRB(3, 2, 7, 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(SundialRadii.xs),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TagAvatar(icon: tag.icon, colorValue: tag.colorValue, size: 16),
          const SizedBox(width: 4),
          Text(tag.name, style: SundialType.label(10, color: color)),
        ],
      ),
    );
  }
}

class _PhotoStrip extends StatelessWidget {
  const _PhotoStrip({required this.paths});

  final List<String> paths;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final cacheSize = (58 * MediaQuery.devicePixelRatioOf(context)).round();
    return LayoutBuilder(
      builder: (context, constraints) {
        const box = 58.0;
        const gap = 6.0;
        final maxSlots = constraints.hasBoundedWidth
            ? ((constraints.maxWidth + gap) / (box + gap)).floor().clamp(1, 64)
            : 3;
        final visibleCount = paths.length <= maxSlots ? paths.length : (maxSlots > 1 ? maxSlots - 1 : 0);
        final visible = paths.take(visibleCount).toList();
        final extra = paths.length - visible.length;
        return Row(
          children: [
            for (final path in visible) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(SundialRadii.xs),
                child: SizedBox(
                  width: box,
                  height: box,
                  child: Image.file(
                    File(path),
                    fit: BoxFit.cover,
                    cacheWidth: cacheSize,
                    cacheHeight: cacheSize,
                    errorBuilder: (context, error, stackTrace) => Container(
                      color: c.surfaceAlt,
                      child: Icon(Icons.image_not_supported_outlined, size: 18, color: c.textTertiary),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: gap),
            ],
            if (extra > 0)
              Container(
                width: box,
                height: box,
                decoration: BoxDecoration(
                  color: c.surfaceAlt,
                  borderRadius: BorderRadius.circular(SundialRadii.xs),
                ),
                alignment: Alignment.center,
                child: Text('+$extra', style: SundialType.label(11, color: c.textSecondary)),
              ),
          ],
        );
      },
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text, required this.color});

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: color),
        const SizedBox(width: 4),
        Text(text, style: SundialType.body(10.5, color: color)),
      ],
    );
  }
}
