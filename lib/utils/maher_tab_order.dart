// SPDX-License-Identifier: GPL-3.0-only
/// Primary phone destinations in reading order. Remaining tools are in More.
const phoneDestinations = ['quran', 'sports', 'Home', 'TV Shows', 'Movies'];

bool phoneLayout(double width, double height, {required bool mobile}) =>
    width < 600 && height > width || mobile && height < 600 && width >= height;

/// TV stays in Home's menu, never in the main row.
List<String> maherTabs(List<String> ids, {required bool rtl}) {
  final others = ids.where((id) => id != 'TV').toList();
  final count = others.length;
  if (others.remove('Home')) {
    final before = [if (others.remove('sports')) 'sports'];
    final after = [
      if (others.remove('seriesQuick')) 'seriesQuick',
      if (others.remove('moviesQuick')) 'moviesQuick',
    ];
    final start = (count ~/ 2 - before.length).clamp(0, others.length);
    others.insertAll(start, [...before, 'Home', ...after]);
  }
  return others;
}
