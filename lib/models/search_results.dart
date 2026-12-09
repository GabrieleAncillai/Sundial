import 'package:sundial_core/sundial_core.dart';

import 'home_item.dart';
import 'journal_entry.dart';

/// Results for the global search. Entries, memories and household items are
/// returned separately so the UI can group them without guessing from titles.
class SearchResults {
  const SearchResults({
    required this.entries,
    required this.homeItems,
    this.journalEntries = const <JournalEntry>[],
  });

  final List<Entry> entries;
  final List<HomeItem> homeItems;
  final List<JournalEntry> journalEntries;

  bool get isEmpty => entries.isEmpty && homeItems.isEmpty && journalEntries.isEmpty;
}
