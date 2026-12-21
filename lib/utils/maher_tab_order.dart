// SPDX-License-Identifier: GPL-3.0-only
/// Logical Row order. TV occupies the physical left edge in either language.
List<String> maherTabs(List<String> ids, {required bool rtl}) {
  final others = [...ids];
  final hasTv = others.remove('TV');
  final center = others.remove('Home');
  if (center) {
    final before = [if (others.remove('sports')) 'sports'];
    final after = [
      if (others.remove('seriesQuick')) 'seriesQuick',
      if (others.remove('moviesQuick')) 'moviesQuick',
    ];
    final start = (ids.length ~/ 2 - before.length - (hasTv && !rtl ? 1 : 0))
        .clamp(0, others.length);
    others.insertAll(start, [...before, 'Home', ...after]);
  }
  return [if (hasTv && !rtl) 'TV', ...others, if (hasTv && rtl) 'TV'];
}
