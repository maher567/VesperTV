// SPDX-License-Identifier: GPL-3.0-only
package com.nox.nox_iptv

/** Pure policy tested without Android framework stubs. The adapter obtains
 * these identities from PackageManager, never from untrusted release JSON. */
internal data class MaherApkIdentity(
    val packageId: String,
    val versionCode: Long,
    val signers: Set<String>,
    val debug: Boolean
) {
    companion object {
        fun requireNewer(installed: MaherApkIdentity, incoming: MaherApkIdentity) {
            require(installed.packageId.isNotBlank() && incoming.packageId == installed.packageId) {
                "Update package does not match the installed app"
            }
            require(installed.versionCode >= 0 && incoming.versionCode > installed.versionCode) {
                "Update version must be newer than the installed app"
            }
            require(installed.signers.isNotEmpty() &&
                installed.signers.none { it.isBlank() } &&
                incoming.signers == installed.signers) {
                "Update signing certificate does not match the installed app"
            }
            require(installed.debug || !incoming.debug) { "Debug APK cannot replace a release app" }
        }
    }
}
