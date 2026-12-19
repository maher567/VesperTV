# CI repair 01

Run: https://github.com/maher567/VesperTV/actions/runs/50493270984

Observed: native Android tests passed; Flutter dependency installation succeeded; analyzer failed with nine syntax diagnostics originating in the truncated Arabic command parser. Eighteen info-level findings also reported. Flutter tests skipped.

Repair: restore full parser and the existing helper using literal concatenation rather than replacement-string semantics (which interpreted the regex end anchor plus quote as a replacement token). Add punctuation regression coverage. Enable existing read-only test workflow on development branch pushes.

Next: verify analyzer and full test suite on the new commit. No success claim until CI returns a passing result. No changes to main, publishing, secrets, or deployment.
