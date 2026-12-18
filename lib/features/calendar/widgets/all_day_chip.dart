import 'package:material_ui/material_ui.dart';
import 'package:sundial_core/sundial_core.dart';

import '../../../core/i18n/l10n.dart';
import '../../../core/widgets/pressable.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_radii.dart';
import '../../../theme/app_typography.dart';
import '../../../theme/sundial_style.dart';
import '../../liquid_feature_recipes.dart';

/// Unique key for one displayed occurrence.
///
/// A multi-day all-day span whose interval is shorter than its span can put
/// two occurrences of the same entry on one day, so the entry id alone is not
/// unique inside a day surface.
String allDayOccurrenceKey(EntryOccurrence occurrence) => '${occurrence.entry.id}@${occurrence.date.iso}';

/// The quiet all-day pill used by the day surfaces.
///
/// Rail chips stay on one line and cap their width so a long title can never
/// become wider than the shelf; the wrapped non-fill surfaces keep the old
/// multi-line behaviour by passing a null [maxLines].
class AllDayChip extends StatelessWidget {
  const AllDayChip({
    super.key,
    required this.occurrence,
    this.onTap,
    this.spaceName,
    this.maxWidth,
    this.maxLines = 1,
  });

  final EntryOccurrence occurrence;

  /// Opens the entry. Null keeps the chip read-only, as on the Calendar page.
  final VoidCallback? onTap;

  /// Spoken by assistive tech; the tint alone does not convey the space.
  final String? spaceName;

  /// Caps a one-line rail chip. Wrapped surfaces leave it unbounded.
  final double? maxWidth;

  /// Rail chips use one line; the wrap surfaces keep the title wrapping.
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final style = context.style;
    final l10n = context.l10n;
    final entry = occurrence.entry;
    final liquid = style.isLiquid;
    final done = occurrence.completed;
    final dueDay = entry.dueDayFor(occurrenceDate: occurrence.date);
    final dueMarker =
        !done &&
        dueDay != null &&
        (dueDay == occurrence.displayDate || dueDay.isBefore(occurrence.displayDate));
    final radius = BorderRadius.circular(SundialRadii.xs);
    final semantics = [
      entry.title,
      if (spaceName != null && spaceName!.isNotEmpty) spaceName!,
      l10n.allDay,
      if (dueMarker) l10n.deadline,
      if (done) l10n.completed,
    ].join(', ');

    final chip = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth ?? double.infinity),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: liquid
              ? liquidCandyFill(c.forSpace(entry.spaceId))
              : style.hasSurfaceGradient
              ? null
              : c.softForSpace(entry.spaceId),
          gradient: !liquid && style.hasSurfaceGradient
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [c.softForSpace(entry.spaceId), style.colors.surface],
                )
              : null,
          borderRadius: radius,
          border: Border.all(
            color: liquid
                ? liquidCandyEdge(c.forSpace(entry.spaceId))
                : c.forSpace(entry.spaceId).withValues(alpha: style.hasSurfaceGradient ? 0.34 : 0.2),
          ),
        ),
        foregroundDecoration: !liquid && style.hasSurfaceGradient && style.gloss
            ? BoxDecoration(borderRadius: radius, gradient: style.glossGradient)
            : null,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (done) ...[Icon(Icons.check, size: 13, color: c.textTertiary), const SizedBox(width: 5)],
            Flexible(
              child: Text(
                entry.title,
                maxLines: maxLines,
                overflow: maxLines == null ? TextOverflow.clip : TextOverflow.ellipsis,
                style: SundialType.body(11.5, weight: FontWeight.w700, color: done ? c.textTertiary : c.text)
                    .copyWith(
                      decoration: done ? TextDecoration.lineThrough : null,
                      decorationColor: c.textTertiary,
                    ),
              ),
            ),
            if (dueMarker) ...[const SizedBox(width: 5), Icon(Icons.flag_rounded, size: 12, color: c.danger)],
          ],
        ),
      ),
    );

    return Semantics(
      container: true,
      button: onTap != null,
      label: semantics,
      onTap: onTap,
      excludeSemantics: true,
      child: onTap == null ? chip : Pressable(onTap: onTap, scale: 0.96, child: chip),
    );
  }
}
