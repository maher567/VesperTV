# Native CI reliability

Update 20 build run 50549083948: native job 155973866402 failed to fetch the instrumented Android SDKs with HTTP 429. This is a dependency-resolution failure, not evidence that the player assertions failed. An independent native job for the same revision is still evaluated separately.

The existing tests use SDK jars for Android 9, 11, 14 and 16 (versions observed in the failed job's resolver errors). CI fetches these exact Robolectric 4.16 jars sequentially with bounded curl retries from Maven Central, verifies SHA-512 using the published checksum, and caches jars plus checksums. Every restored cache entry is rehashed before use. The directory is exported only after all four verify. Robolectric then uses its documented local dependency directory. No test cases or SDK levels are filtered. A missing SDK will fail the suite and must be added explicitly. No production dependencies or playback code changed.

Checksum validation protects against transfer corruption, not a compromise of the upstream repository/cache trust boundary. No credentials, APK distribution, or additional releases. Fresh CI must demonstrate that prefetch and all assertions succeed. The verified-preview branch is unchanged while its build completes.

Reference: https://robolectric.org/blog/2023/11/11/improving-android-all-downloading/
