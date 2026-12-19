// SPDX-License-Identifier: GPL-3.0-only
package com.nox.nox_iptv

import org.junit.Assert.assertThrows
import org.junit.Test

class MaherApkPolicyTest {
    private val current = MaherApkIdentity(
        "io.github.maher567.streampro", 1356L, setOf("fixture-signer-a"), false)
    private val next = current.copy(versionCode = 1357L)

    @Test fun permitsSamePackageSameSignerNewerVersion() {
        MaherApkIdentity.requireNewer(current, next)
    }

    @Test fun rejectsDifferentPackageAndDebugVariant() {
        for (id in listOf("com.nox.nox_iptv", current.packageId + ".debug",
            current.packageId + ".alpha", "")) {
            assertThrows(IllegalArgumentException::class.java) {
                MaherApkIdentity.requireNewer(current, next.copy(packageId = id))
            }
        }
    }

    @Test fun rejectsDowngradeAndEqualVersion() {
        for (code in listOf(-1L, 1355L, 1356L)) {
            assertThrows(IllegalArgumentException::class.java) {
                MaherApkIdentity.requireNewer(current, next.copy(versionCode = code))
            }
        }
    }

    @Test fun rejectsSignerSubstitutionAdditionRemovalAndEmptySet() {
        for (signers in listOf(emptySet(), setOf("fixture-signer-b"),
            setOf("fixture-signer-a", "fixture-signer-b"))) {
            assertThrows(IllegalArgumentException::class.java) {
                MaherApkIdentity.requireNewer(current, next.copy(signers = signers))
            }
        }
        assertThrows(IllegalArgumentException::class.java) {
            MaherApkIdentity.requireNewer(current.copy(signers = emptySet()), next.copy(signers = emptySet()))
        }
        assertThrows(IllegalArgumentException::class.java) {
            MaherApkIdentity.requireNewer(current.copy(signers = setOf("")), next.copy(signers = setOf("")))
        }
    }

    @Test fun exactMultipleSignerSetIsOrderIndependent() {
        val installed = current.copy(signers = setOf("a", "b"))
        MaherApkIdentity.requireNewer(installed, next.copy(signers = setOf("b", "a")))
        assertThrows(IllegalArgumentException::class.java) {
            MaherApkIdentity.requireNewer(installed, next.copy(signers = setOf("a")))
        }
    }

    @Test fun rejectsDebugReplacingRelease() {
        assertThrows(IllegalArgumentException::class.java) {
            MaherApkIdentity.requireNewer(current, next.copy(debug = true))
        }
    }

    @Test fun supportsVersionCodesLargerThanInt() {
        MaherApkIdentity.requireNewer(current.copy(versionCode = 2147483648L),
            next.copy(versionCode = 2147483649L))
    }
}
