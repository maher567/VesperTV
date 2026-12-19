import 'package:flutter_test/flutter_test.dart';
import 'package:nox_iptv/services/maher_content_search.dart';

void main() {
  test('scope rejects stale queries, viewer switches and repeated searches', () {
    const scope = ContentSearchScope(query: 'film', viewer: 2, generation: 4);
    expect(scope.matches(query: 'film', viewer: 2, generation: 4), isTrue);
    expect(scope.matches(query: 'films', viewer: 2, generation: 4), isFalse);
    expect(scope.matches(query: 'film', viewer: 3, generation: 4), isFalse);
    expect(scope.matches(query: 'film', viewer: 2, generation: 5), isFalse);
  });

  test('exact results win, ties stay stable, provider aliases are preserved', () {
    final input = [
      (1, 'Spider-Man: Homecoming'),
      (2, 'Alias from provider'),
      (3, 'Spider-Man'),
      (4, 'Spider Man'),
      (5, 'The Spider-Man'),
    ];
    final result = rankUnifiedContent(input,
        query: 'spiderman', titleOf: (item) => item.$2);
    expect(result.map((item) => item.$1), [3, 4, 1, 5, 2]);
    expect(input.first.$1, 1);
    expect(result.length, input.length);
  });

  test('Arabic exact title ranks before longer titles', () {
    expect(rankUnifiedContent(['العالم الجديد', 'العالم', 'قصة العالم'],
        query: 'العالم', titleOf: (item) => item),
        ['العالم', 'العالم الجديد', 'قصة العالم']);
  });

  test('empty query keeps provider order and identities', () {
    final input = ['B', 'A', 'B'];
    expect(rankUnifiedContent(input, query: ' ', titleOf: (item) => item),
        input);
  });
}
