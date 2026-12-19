// SPDX-License-Identifier: GPL-3.0-only
package com.nox.nox_iptv

import android.content.Context
import android.content.pm.ApplicationInfo
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.content.pm.Signature
import android.os.Build
import java.io.File

/**
 * Only allow an APK that updates this installed variant, signed by exactly
 * its current signer set and with a higher Android version code.
 * Companion apps and signing-key rotation require their own future policy.
 * The system installer still performs its normal verification/confirmation.
 */
internal object MaherApkPolicy {
    @Suppress("DEPRECATION")
    fun requireUpdate(context: Context, candidate: File): File {
        val expected = File(context.cacheDir.canonicalFile, "noxplayer_update.apk")
        val file = candidate.canonicalFile
        require(file == expected && file.isFile && file.length() > 0) {
            "Update must be a complete APK in the app's private cache"
        }
        val pm = context.packageManager
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            PackageManager.GET_SIGNING_CERTIFICATES
        } else {
            PackageManager.GET_SIGNATURES
        }
        val installed = pm.getPackageInfo(context.packageName, flags)
        val archive = pm.getPackageArchiveInfo(file.path, flags)
            ?: throw IllegalArgumentException("Invalid update APK")
        require(archive.packageName == context.packageName) {
            "Update package does not match the installed app"
        }
        require(versionCode(archive) > versionCode(installed)) {
            "Update version must be newer than the installed app"
        }
        val current = signers(installed)
        val incoming = signers(archive)
        require(current.isNotEmpty() && incoming == current) {
            "Update signing certificate does not match the installed app"
        }
        val info = archive.applicationInfo
            ?: throw IllegalArgumentException("Missing APK application information")
        val isDebug = info.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0
        val installedDebug = context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0
        require(installedDebug || !isDebug) { "Debug APK cannot replace a release app" }
        return file
    }

    @Suppress("DEPRECATION")
    private fun versionCode(info: PackageInfo): Long =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) info.longVersionCode
        else info.versionCode.toLong()

    @Suppress("DEPRECATION")
    private fun signers(info: PackageInfo): Set<Signature> =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.signingInfo?.apkContentsSigners?.toSet() ?: emptySet()
        } else {
            info.signatures?.toSet() ?: emptySet()
        }
}
