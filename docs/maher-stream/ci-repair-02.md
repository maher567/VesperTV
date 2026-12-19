# CI repair 02

Run 50493928212 revealed a duplicated file tail after the first parser repair. Reconstruct vesper_commands.dart from the original baseline, preserving its complete helper/table section byte-for-byte. Move Arabic grammar into a Dart part file; retain the same public API and localOnly marker. Validate committed contents before moving the development ref. Flutter analyzer and tests must still pass in CI.
