# Relay transport hardening

The relay transport rejects missing/unsupported origins, userinfo, and the original project's domain before network I/O; disables automatic redirects on pairing, log, transfer, sync, remote assistance and AI relay requests. Viewer-specified HTTP sync roots and loopback fixtures remain supported, but must use their final URL (redirects are not followed). The AI bridge does not publish or poll a relative connector URL when no independent relay is configured; tests use an explicit isolated origin. Includes a real loopback redirect regression.

This does not implement a production DNS/IP pinning policy, certificate pinning, APK updater redirect verification or independent server deployment. The existing updater is disabled by default; signing, public relay and release distribution remain blocked. Review test results before integrating.
