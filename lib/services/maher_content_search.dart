// SPDX-License-Identifier: GPL-3.0-only
import '../utils/title_search.dart';

/// Captures the applied query and viewer, not credentials or source URLs.
class ContentSearchScope {
  const ContentSearchScope({
    required this.query,
    required this.viewer,
    required this.generation,
  });
  final String query;
  final int viewer;
  final int generation;

  bool matches({
    required String query,
    required int viewer,
    required int generation,
  }) =>
      this.query == query &&
      this.viewer == viewer &&
      this.generation == generation;
}

/// Stable relevance ordering for already-authorized, already-deduplicated
/// results. Exact title first, then the existing title matching tiers.
/// Keep provider alias matches that do not match the display title.
/// No cross-source title inference, no new stream lookup or network request.
List<T> rankUnifiedContent<T>(
  Iterable<T> items, {
  required String query,
  required String Function(T) titleOf,
}) {
  final search = TitleSearch(query);
  if (search.isEmpty) return items.toList();
  final ranked = [
    for (final (index, item) in items.indexed)
      (
        index: index,
        item: item,
        rank: _rank(search, titleOf(item)),
      )
  ]..sort((a, b) {
      final order = a.rank.compareTo(b.rank);
      return order == 0 ? a.index.compareTo(b.index) : order;
    });
  return [for (final row in ranked) row.item];
}

int _rank(TitleSearch search, String title) {
  final prepared = TitleSearch.prepare(title);
  if (prepared.joined == search.compact) return 0;
  final rank = search.rankFolded(prepared);
  return rank == null ? 5 : rank + 1;
}
