// Copyright (C) 2026 VesperTV contributors
// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter/foundation.dart';

/// The alpha build installed beside VesperTV for the alpha testers (owner,
/// 2026-12-04): app id com.nox.nox_iptv.alpha, its own data, name, icon and
/// link scheme. Built with
/// `--android-project-arg=vesperAlpha=true --dart-define=VESPER_ALPHA=true`.
/// It never offers the regular app's updates (they would install the other
/// app); new alpha builds come through the alpha group.
const bool kAlphaBuild = bool.fromEnvironment('VESPER_ALPHA');

const bool kOfflineP2 =
    kDebugMode && kAlphaBuild && bool.fromEnvironment('VESPER_P2');

/// Independent fork display name. Alpha retains a visible preview label.
const String kAppDisplayName =
    kAlphaBuild ? 'Maher Stream Pro Alpha' : 'Maher Stream Pro';

/// Public Android identity is independent of the legacy internal namespace.
/// Debug Android links target the installed debug variant; desktop links
/// continue targeting the normal Android app.
bool get kAndroidDebugBuild =>
    kDebugMode && !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

String get kAppLinkScheme => kOfflineP2
    ? 'maherstream-alpha-p2-debug'
    : maherAppLinkScheme(alpha: kAlphaBuild, debug: kAndroidDebugBuild);
String get kAndroidApplicationId => kOfflineP2
    ? 'io.github.maher567.streampro.alpha.p2.debug'
    : maherAndroidApplicationId(alpha: kAlphaBuild, debug: kAndroidDebugBuild);

String maherAppLinkScheme({required bool alpha, required bool debug}) =>
    'maherstream${alpha ? '-alpha' : ''}${debug ? '-debug' : ''}';
String maherAndroidApplicationId({required bool alpha, required bool debug}) =>
    'io.github.maher567.streampro${alpha ? '.alpha' : ''}${debug ? '.debug' : ''}';

bool isMaherAppLinkScheme(String scheme) => const {
      'maherstream',
      'maherstream-alpha',
      'maherstream-debug',
      'maherstream-alpha-debug',
    }.contains(scheme);
