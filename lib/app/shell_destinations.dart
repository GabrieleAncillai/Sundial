import 'package:material_ui/material_ui.dart';

/// The shell's destinations in the order of the page stack and desktop rail.
///
/// The index of a value in this enum is also its index in [shellDestinations]
/// and in the shell's `IndexedStack`.
enum ShellDestination { today, work, home, personal, plan, journal, stats, finance }

typedef ShellDestinationSpec = ({ShellDestination id, IconData icon, IconData selectedIcon});

/// Every destination, in [ShellDestination] order.
const shellDestinations = <ShellDestinationSpec>[
  (id: ShellDestination.today, icon: Icons.today_outlined, selectedIcon: Icons.today),
  (id: ShellDestination.work, icon: Icons.work_outline, selectedIcon: Icons.work),
  (id: ShellDestination.home, icon: Icons.home_outlined, selectedIcon: Icons.home),
  (id: ShellDestination.personal, icon: Icons.people_outline, selectedIcon: Icons.people),
  (id: ShellDestination.plan, icon: Icons.calendar_month_outlined, selectedIcon: Icons.calendar_month),
  (id: ShellDestination.journal, icon: Icons.menu_book_outlined, selectedIcon: Icons.menu_book),
  (id: ShellDestination.stats, icon: Icons.insights_outlined, selectedIcon: Icons.insights),
  (
    id: ShellDestination.finance,
    icon: Icons.account_balance_wallet_outlined,
    selectedIcon: Icons.account_balance_wallet,
  ),
];

/// Destinations shown in the desktop rail. Stats lives in Settings now, so it
/// is absent from the main rail; the phone bar adds it optionally via settings.
List<ShellDestinationSpec> get sidebarDestinations => [
  for (final spec in shellDestinations)
    if (spec.id != ShellDestination.stats) spec,
];

/// The phone bottom bar. Five slots by default; [showStats] inserts the Stats
/// slot before Finance, returning to the full six-slot layout.
List<List<ShellDestination>> phoneSlotsFor(bool showStats) => [
  const [ShellDestination.today],
  const [ShellDestination.work, ShellDestination.home, ShellDestination.personal],
  const [ShellDestination.plan],
  const [ShellDestination.journal],
  if (showStats) const [ShellDestination.stats],
  const [ShellDestination.finance],
];

/// Position of the Spaces slot in [phoneSlotsFor].
const int phoneSpacesSlot = 1;

/// Icons for the Spaces slot itself; the three spaces use their own glyphs
/// inside the shelf.
const IconData spacesTabIcon = Icons.layers_outlined;
const IconData spacesTabSelectedIcon = Icons.layers;

/// Index into [phoneSlotsFor] for a destination, or -1 when unmapped.
int phoneSlotFor(ShellDestination destination, {bool showStats = false}) =>
    phoneSlotsFor(showStats).indexWhere((slot) => slot.contains(destination));

/// The destination that renders a space's overview page.
ShellDestination spaceDestination(String spaceId) => switch (spaceId) {
  'home' => ShellDestination.home,
  'personal' => ShellDestination.personal,
  _ => ShellDestination.work,
};

/// The space id a space destination renders, or null for other destinations.
String? spaceIdFor(ShellDestination destination) => switch (destination) {
  ShellDestination.work => 'work',
  ShellDestination.home => 'home',
  ShellDestination.personal => 'personal',
  _ => null,
};

/// A stable order for the spaces inside the second-level shelf.
const spaceShelfOrder = <String>['work', 'home', 'personal'];
