// Copyright (C) 2026 VesperTV contributors
// SPDX-License-Identifier: GPL-3.0-only

package com.nox.nox_iptv

import android.content.Context

/** Link identity follows the actual installed variant, including debug. */
object AppLinks {
    fun isAlpha(context: Context): Boolean = context.packageName.endsWith(".alpha") ||
        context.packageName.endsWith(".alpha.debug")

    fun scheme(context: Context): String {
        val base = if (isAlpha(context)) "maherstream-alpha" else "maherstream"
        return if (context.packageName.endsWith(".debug")) "$base-debug" else base
    }

    fun isOurs(scheme: String?): Boolean = scheme in setOf(
        "maherstream", "maherstream-alpha", "maherstream-debug", "maherstream-alpha-debug")
}
