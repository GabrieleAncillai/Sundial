import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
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
                entry.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: SundialType.body(14.5, weight: FontWeight.w700, color: c.text),
              ),
              if (entry.body.trim().isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  entry.body.trim(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: SundialType.body(12.5, color: c.textSecondary),
                ),
              ],
              if (entry.place.trim().isNotEmpty ||
                  entry.amount != null ||
                  selectedTags.isNotEmpty ||
                  showDate) ...[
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
                    if (entry.place.trim().isNotEmpty)
                      _Meta(icon: Icons.place_outlined, text: entry.place.trim(), color: c.textSecondary),
                    if (entry.amount case final amount?)
                      _Meta(
                        icon: Icons.payments_outlined,
                        text: formatJournalAmount(context, amount, entry.currency),
                        color: c.success,
                      ),
                    for (final tag in selectedTags.take(4))
                      Container(
                        padding: const EdgeInsets.fromLTRB(3, 2, 7, 2),
                        decoration: BoxDecoration(
                          color: Color(tag.colorValue).withValues(alpha: 0.13),
                          borderRadius: BorderRadius.circular(SundialRadii.xs),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TagAvatar(icon: tag.icon, colorValue: tag.colorValue, size: 15),
                            const SizedBox(width: 4),
                            Text(tag.name, style: SundialType.label(10, color: Color(tag.colorValue))),
                          ],
                        ),
                      ),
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

/// Formats an amount with its stored symbol. An empty symbol keeps the number
/// plain instead of inventing a currency.
String formatJournalAmount(BuildContext context, double amount, String currency) {
  final locale = Localizations.localeOf(context).toLanguageTag();
  final symbol = currency.trim();
  if (symbol.isEmpty) return NumberFormat.decimalPattern(locale).format(amount);
  return NumberFormat.currency(locale: locale, symbol: symbol).format(amount);
}
