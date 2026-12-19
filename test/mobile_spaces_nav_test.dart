import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/app/shell_destinations.dart';
import 'package:sundial/app/spaces_shelf.dart';
import 'package:sundial/core/icons/aero_glyph.dart';
import 'package:sundial/core/widgets/sundial_nav_bar.dart';
import 'package:sundial/core/widgets/sundial_shelf.dart';
import 'package:sundial/theme/app_theme.dart';
import 'package:sundial/theme/sundial_style.dart';
import 'package:sundial_core/sundial_core.dart';

void main() {
  const spaces = <Space>[
    Space(id: 'work', name: 'Work', colorValue: 0xFF4A6FA5),
    Space(id: 'home', name: 'Home', colorValue: 0xFF5B7F6B),
    Space(id: 'personal', name: 'Personal', colorValue: 0xFFB07D5C),
  ];

  Widget host(Widget child, {SundialVisualStyle visualStyle = SundialVisualStyle.aero}) => MaterialApp(
    theme: SundialTheme.forStyle(visualStyle, Brightness.dark),
    home: Scaffold(body: Center(child: child)),
  );

  group('phone destination map', () {
    test('the destination list follows the enum order', () {
      expect(shellDestinations.map((spec) => spec.id).toList(), ShellDestination.values);
      expect(sidebarDestinations.map((spec) => spec.id), isNot(contains(ShellDestination.stats)));
      expect(sidebarDestinations, hasLength(ShellDestination.values.length - 1));
    });

    test('five phone slots cover every main destination; the toggle adds Stats', () {
      final base = phoneSlotsFor(false);
      expect(base, hasLength(5));
      final covered = [for (final slot in base) ...slot];
      expect(covered.toSet(), ShellDestination.values.toSet()..remove(ShellDestination.stats));
      expect(covered, hasLength(ShellDestination.values.length - 1));
      expect(phoneSlotFor(ShellDestination.stats), -1);

      final withStats = phoneSlotsFor(true);
      expect(withStats, hasLength(6));
      final all = [for (final slot in withStats) ...slot];
      expect(all.toSet(), ShellDestination.values.toSet());
      expect(all, hasLength(ShellDestination.values.length));
    });

    test('the Spaces slot owns the three spaces and the rest are single', () {
      for (final slots in [phoneSlotsFor(false), phoneSlotsFor(true)]) {
        expect(slots[phoneSpacesSlot].toSet(), {
          ShellDestination.work,
          ShellDestination.home,
          ShellDestination.personal,
        });
        for (var i = 0; i < slots.length; i++) {
          if (i == phoneSpacesSlot) continue;
          expect(slots[i], hasLength(1), reason: 'slot $i');
        }
      }
    });

    test('every destination resolves to its phone slot', () {
      expect(phoneSlotFor(ShellDestination.today), 0);
      for (final slots in [phoneSlotsFor(false), phoneSlotsFor(true)]) {
        final showStats = slots.length == 6;
        for (final destination in slots[phoneSpacesSlot]) {
          expect(phoneSlotFor(destination, showStats: showStats), phoneSpacesSlot);
        }
        expect(phoneSlotFor(ShellDestination.plan, showStats: showStats), 2);
        expect(phoneSlotFor(ShellDestination.journal, showStats: showStats), 3);
        expect(phoneSlotFor(ShellDestination.finance, showStats: showStats), showStats ? 5 : 4);
      }
      expect(phoneSlotFor(ShellDestination.stats, showStats: true), 4);
    });

    test('space ids round-trip through their destination', () {
      for (final id in spaceShelfOrder) {
        expect(spaceIdFor(spaceDestination(id)), id);
      }
      expect(spaceIdFor(ShellDestination.plan), isNull);
      expect(spaceShelfOrder, ['work', 'home', 'personal']);
    });
  });

  group('SpacesShelf', () {
    testWidgets('shows the three spaces on the shared shelf surface', (tester) async {
      await tester.pumpWidget(
        host(SpacesShelf(spaces: spaces, selectedSpaceId: 'work', onSelected: (_) {}, caretX: 90)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Work'), findsOneWidget);
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Personal'), findsOneWidget);
      expect(find.byType(SundialShelf), findsOneWidget);
      // Same width as three 76 dp items plus the 6 dp slot padding.
      expect(tester.getSize(find.byType(SundialShelf)), const Size(SpacesShelf.width, SundialNavBar.height));
      expect(tester.getSize(find.byType(SpacesShelf)), const Size(SpacesShelf.width, SpacesShelf.height));
      expect(tester.takeException(), isNull);
    });

    testWidgets('marks the selected space and reports taps', (tester) async {
      String? chosen;
      await tester.pumpWidget(
        host(
          SpacesShelf(spaces: spaces, selectedSpaceId: 'home', onSelected: (id) => chosen = id, caretX: 90),
        ),
      );
      await tester.pumpAndSettle();

      final items = tester.widgetList<SundialShelfItem>(find.byType(SundialShelfItem)).toList();
      expect(items.map((item) => item.label), ['Work', 'Home', 'Personal']);
      expect(items[1].selected, isTrue);
      expect(items[0].selected, isFalse);
      // The selected item is tinted with its own space colour, not the accent.
      expect(items[1].tint, const Color(0xFF5B7F6B));

      await tester.tap(find.text('Personal'));
      await tester.pump();
      expect(chosen, 'personal');
    });

    testWidgets('centres the caret on the Spaces slot', (tester) async {
      await tester.pumpWidget(
        host(SpacesShelf(spaces: spaces, selectedSpaceId: 'work', onSelected: (_) {}, caretX: 96.25)),
      );
      await tester.pumpAndSettle();

      final caret = tester.getCenter(find.byKey(const ValueKey('spaces-shelf-caret')));
      final shelfLeft = tester.getTopLeft(find.byType(SpacesShelf)).dx;
      expect(caret.dx - shelfLeft, moreOrLessEquals(96.25, epsilon: 0.01));
      expect(tester.takeException(), isNull);
    });
  });

  group('bottom bar with the spaces dot', () {
    const items = <SundialNavItem>[
      (icon: Icons.today_outlined, selectedIcon: Icons.today, label: 'Today'),
      (icon: Icons.layers_outlined, selectedIcon: Icons.layers, label: 'Spaces'),
      (icon: Icons.calendar_month_outlined, selectedIcon: Icons.calendar_month, label: 'Plan'),
      (icon: Icons.menu_book_outlined, selectedIcon: Icons.menu_book, label: 'Journal'),
      (icon: Icons.insights_outlined, selectedIcon: Icons.insights, label: 'Stats'),
      (
        icon: Icons.account_balance_wallet_outlined,
        selectedIcon: Icons.account_balance_wallet,
        label: 'Finance',
      ),
    ];

    Widget bar({double width = 344, Map<int, Color> dots = const {}}) => host(
      SizedBox(
        width: width,
        height: SundialNavBar.height,
        child: SundialNavBar(index: 1, items: items, dots: dots, onSelected: (_) {}),
      ),
    );

    testWidgets('a six-slot phone bar keeps icons only and marks the active space', (tester) async {
      await tester.pumpWidget(bar(dots: const {1: Color(0xFF4A6FA5)}));
      await tester.pumpAndSettle();

      // 360 dp phone: 55.3 dp slots stay under the label threshold.
      for (final item in items) {
        expect(find.text(item.label), findsNothing, reason: item.label);
      }
      final dot = tester.widget<Container>(find.byKey(const ValueKey('shelf-item-dot')));
      expect((dot.decoration! as BoxDecoration).color, const Color(0xFF4A6FA5));

      // The dot overlays the item instead of pushing its glyph up.
      final glyphs = find.descendant(of: find.byType(SundialShelfItem), matching: find.byType(AeroGlyph));
      final centres = [for (var i = 0; i < items.length; i++) tester.getCenter(glyphs.at(i)).dy];
      expect(centres.toSet(), hasLength(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('no dot is drawn when no space is active', (tester) async {
      await tester.pumpWidget(bar());
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('shelf-item-dot')), findsNothing);
    });
  });
}
