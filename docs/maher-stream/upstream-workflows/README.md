# Archived upstream automation

These nine upstream workflow files are retained verbatim for review, not active GitHub Actions workflows. Do not restore them until independent credentials, publishing targets, permissions and triggers have been reviewed. Only `.github/workflows/tests.yml` remains active. It runs Flutter analysis/tests and native player tests with read-only permissions. It does not publish releases.

Review this PR and merge before enabling Actions on the fork. Run Tests manually against feature/arabic-foundation; keep the application PR separate until actual test results are reviewed. The feature branch still needs to incorporate this isolation before merging.
