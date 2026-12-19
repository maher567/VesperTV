// SPDX-License-Identifier: GPL-3.0-only
// Run: dart tools/maher_build/audit_arabic.dart [--require-complete]
import 'dart:convert';
import 'dart:io';
import '../../lib/l10n/ar.dart';
import '../../lib/l10n/fr.dart';

void main(List<String> args) {
  // French is the mature reference catalog, including optional stream features.
  // This measures dictionary coverage, not visual/linguistic completeness.
  final reference = {...kFr.keys, ...kFrStreams.keys};
  final arabic = {...kAr, ...kArStreams};
  final wrongPartition = [
    ...kFr.keys.where((key) => !kAr.containsKey(key)),
    ...kFrStreams.keys.where((key) => !kArStreams.containsKey(key)),
    ...kAr.keys.where(kArStreams.containsKey),
  ];
  final covered = reference.where(arabic.containsKey).length;
  final missing = reference.where((key) => !arabic.containsKey(key)).toList()..sort();
  final placeholders = RegExp(r'\{[a-zA-Z0-9_]+\}');
  String tokens(String s) =>
      (placeholders.allMatches(s).map((m) => m[0]!).toList()..sort()).join('|');
  final errors = arabic.entries.where((e) => e.value.trim().isEmpty ||
      tokens(e.key) != tokens(e.value)).map((e) => e.key).toList();
  print(jsonEncode({'reference_keys': reference.length, 'arabic_keys': arabic.length,
    'covered_reference_keys': covered, 'missing_reference_keys': missing.length,
    'placeholder_errors': errors.length,
    'partition_errors': wrongPartition.length}));
  if (args.contains('--list-missing')) {
    print(const JsonEncoder.withIndent('  ').convert(missing));
  }
  if (wrongPartition.isNotEmpty) {
    stderr.writeln('Incorrect catalog partition: ${wrongPartition.join(", ")}');
    exitCode = 1;
  }
  if (errors.isNotEmpty) {
    stderr.writeln(errors.join('\n'));
    exitCode = 1;
  }
  if (args.contains('--require-complete') && missing.isNotEmpty) exitCode = 1;
}
