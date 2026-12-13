import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/features/tags/widgets/tag_avatar.dart';
import 'package:sundial/features/tags/widgets/tag_chip.dart';
import 'package:sundial/theme/app_theme.dart';
import 'package:sundial_core/sundial_core.dart';

void main() {
  const tag = Tag(id: 'health', name: 'Health', colorValue: 0xFF4A6FA5);

  Widget host({required bool selected, VoidCallback? onTap}) => MaterialApp(
    theme: SundialTheme.light,
    home: Scaffold(
      body: Center(
        child: TagChip(tag: tag, selected: selected, onTap: onTap ?? () {}),
      ),
    ),
  );

  testWidgets('tag chips use one icon size in every state', (tester) async {
    await tester.pumpWidget(host(selected: false));
    expect(tester.widget<TagAvatar>(find.byType(TagAvatar)).size, 16);
    expect(find.byIcon(Icons.check_rounded), findsNothing);

    await tester.pumpWidget(host(selected: true));
    await tester.pumpAndSettle();
    expect(find.byType(TagAvatar), findsNothing);
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
  });

  testWidgets('the selected state is filled, rimmed and flagged to a11y', (tester) async {
    await tester.pumpWidget(host(selected: false));
    await tester.pumpAndSettle();
    final plain = tester.widget<AnimatedContainer>(find.byType(AnimatedContainer));
    final plainDecoration = plain.decoration! as BoxDecoration;

    final semantics = tester.getSemantics(find.byType(TagChip));
    expect(semantics, isSemantics(isSelected: false, hasSelectedState: true));

    await tester.pumpWidget(host(selected: true));
    await tester.pumpAndSettle();
    final activeDecoration =
        tester.widget<AnimatedContainer>(find.byType(AnimatedContainer)).decoration! as BoxDecoration;
    expect(activeDecoration.border, isNotNull);
    expect((activeDecoration.border! as Border).top.width, 1.5);
    expect(activeDecoration.color, isNot(plainDecoration.color));

    final selectedSemantics = tester.getSemantics(find.byType(TagChip));
    expect(selectedSemantics, isSemantics(isSelected: true, hasSelectedState: true));
  });

  testWidgets('tapping a tag chip reports the tap', (tester) async {
    var taps = 0;
    await tester.pumpWidget(host(selected: false, onTap: () => taps++));
    await tester.tap(find.byType(TagChip));
    expect(taps, 1);
  });
}
