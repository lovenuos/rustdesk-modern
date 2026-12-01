import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:get/get.dart';

const String kModernUiEnabledKey = 'modern-ui-enabled';
const String kModernUiAccentKey = 'modern-ui-accent';
const String kModernCapsuleAutoHideKey = 'modern-capsule-auto-hide';

enum ModernAccent { cyan, blue, mono }

class ModernPalette {
  final bool isDark;
  final Color bgWindow;
  final Color bgSidebar;
  final Color bgSurface;
  final Color bgHover;
  final Color bgInput;
  final Color bgElevated;
  final Color borderSubtle;
  final Color borderStrong;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color pillBg;
  final Color pillActiveBg;
  final Color accent;
  final Color accentHover;
  final Color accentSoft;
  final Color accentBorder;
  final Color accentForeground;
  final Color statusOnline;
  final Color statusOffline;
  final Color statusWarn;
  final Color statusDanger;

  const ModernPalette({
    required this.isDark,
    required this.bgWindow,
    required this.bgSidebar,
    required this.bgSurface,
    required this.bgHover,
    required this.bgInput,
    required this.bgElevated,
    required this.borderSubtle,
    required this.borderStrong,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.pillBg,
    required this.pillActiveBg,
    required this.accent,
    required this.accentHover,
    required this.accentSoft,
    required this.accentBorder,
    required this.accentForeground,
    required this.statusOnline,
    required this.statusOffline,
    required this.statusWarn,
    required this.statusDanger,
  });

  static ModernPalette resolve(BuildContext context, ModernAccent accentKind) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return of(isDark: isDark, accentKind: accentKind);
  }

  static ModernPalette of({
    required bool isDark,
    required ModernAccent accentKind,
  }) {
    late final Color accent;
    late final Color accentHover;
    late final Color accentFg;

    switch (accentKind) {
      case ModernAccent.cyan:
        accent = isDark ? const Color(0xFF00D2B4) : const Color(0xFF00B89C);
        accentHover =
            isDark ? const Color(0xFF14E6C7) : const Color(0xFF00A38A);
        accentFg = isDark ? const Color(0xFF052621) : const Color(0xFFFFFFFF);
        break;
      case ModernAccent.blue:
        accent = const Color(0xFF3B82F6);
        accentHover = const Color(0xFF60A5FA);
        accentFg = const Color(0xFFFFFFFF);
        break;
      case ModernAccent.mono:
        accent = isDark ? const Color(0xFFE2E8F0) : const Color(0xFF111827);
        accentHover =
            isDark ? const Color(0xFFFFFFFF) : const Color(0xFF1F2937);
        accentFg = isDark ? const Color(0xFF0F172A) : const Color(0xFFFFFFFF);
        break;
    }

    if (isDark) {
      return ModernPalette(
        isDark: true,
        bgWindow: const Color(0xFF111317),
        bgSidebar: const Color(0xFF16191F),
        bgSurface: const Color(0xFF1C2028),
        bgHover: const Color(0xFF232833),
        bgInput: const Color(0xFF14171D),
        bgElevated: const Color(0xE6181C24),
        borderSubtle: const Color(0x14FFFFFF),
        borderStrong: const Color(0x26FFFFFF),
        textPrimary: const Color(0xFFF1F5F9),
        textSecondary: const Color(0xFF94A3B8),
        textMuted: const Color(0xFF64748B),
        pillBg: const Color(0x0DFFFFFF),
        pillActiveBg: const Color(0x1CFFFFFF),
        accent: accent,
        accentHover: accentHover,
        accentSoft: accent.withAlpha(34),
        accentBorder: accent.withAlpha(115),
        accentForeground: accentFg,
        statusOnline: const Color(0xFF22C55E),
        statusOffline: const Color(0xFF64748B),
        statusWarn: const Color(0xFFF59E0B),
        statusDanger: const Color(0xFFEF4444),
      );
    }

    return ModernPalette(
      isDark: false,
      bgWindow: const Color(0xFFF5F6F8),
      bgSidebar: const Color(0xFFFFFFFF),
      bgSurface: const Color(0xFFFFFFFF),
      bgHover: const Color(0xFFF8FAFC),
      bgInput: const Color(0xFFF1F4F8),
      bgElevated: const Color(0xEBFFFFFF),
      borderSubtle: const Color(0xFFE5E7EB),
      borderStrong: const Color(0xFFD1D5DB),
      textPrimary: const Color(0xFF0F172A),
      textSecondary: const Color(0xFF475569),
      textMuted: const Color(0xFF94A3B8),
      pillBg: const Color(0x0D0F172A),
      pillActiveBg: const Color(0xFFFFFFFF),
      accent: accent,
      accentHover: accentHover,
      accentSoft: accent.withAlpha(28),
      accentBorder: accent.withAlpha(115),
      accentForeground: accentFg,
      statusOnline: const Color(0xFF16A34A),
      statusOffline: const Color(0xFF94A3B8),
      statusWarn: const Color(0xFFD97706),
      statusDanger: const Color(0xFFDC2626),
    );
  }
}

class ModernUiController extends GetxController {
  static ModernUiController get instance {
    if (!Get.isRegistered<ModernUiController>()) {
      Get.put(ModernUiController(), permanent: true);
    }
    return Get.find<ModernUiController>();
  }

  final RxBool enabled = true.obs;
  final Rx<ModernAccent> accent = ModernAccent.cyan.obs;
  final RxBool capsuleAutoHide = false.obs;
  bool _loaded = false;

  /// Synchronous check safe to call from `build()` in both main and remote windows.
  static bool isModernEnabledSync() {
    if (!isDesktop || isWeb) return false;
    try {
      final raw = bind.mainGetLocalOption(key: kModernUiEnabledKey);
      return raw != 'N';
    } catch (_) {
      return true;
    }
  }

  static ModernAccent loadAccentSync() {
    try {
      final raw = bind.mainGetLocalOption(key: kModernUiAccentKey);
      switch (raw) {
        case 'blue':
          return ModernAccent.blue;
        case 'mono':
          return ModernAccent.mono;
        default:
          return ModernAccent.cyan;
      }
    } catch (_) {
      return ModernAccent.cyan;
    }
  }

  void ensureLoaded() {
    if (_loaded) return;
    _loaded = true;
    enabled.value = isModernEnabledSync();
    accent.value = loadAccentSync();
    try {
      capsuleAutoHide.value =
          bind.mainGetLocalOption(key: kModernCapsuleAutoHideKey) == 'Y';
    } catch (_) {}
  }

  Future<void> setEnabled(bool value) async {
    enabled.value = value;
    await bind.mainSetLocalOption(
      key: kModernUiEnabledKey,
      value: value ? 'Y' : 'N',
    );
  }

  Future<void> setAccent(ModernAccent next) async {
    accent.value = next;
    final val = next == ModernAccent.blue
        ? 'blue'
        : next == ModernAccent.mono
            ? 'mono'
            : 'cyan';
    await bind.mainSetLocalOption(key: kModernUiAccentKey, value: val);
  }

  Future<void> setCapsuleAutoHide(bool value) async {
    capsuleAutoHide.value = value;
    await bind.mainSetLocalOption(
      key: kModernCapsuleAutoHideKey,
      value: value ? 'Y' : 'N',
    );
  }

  Future<void> toggleDarkMode(BuildContext context) async {
    final isCurrentlyDark = Theme.of(context).brightness == Brightness.dark;
    final nextMode = isCurrentlyDark ? ThemeMode.light : ThemeMode.dark;
    await MyTheme.changeDarkMode(nextMode);
  }
}

TextStyle modernTabularStyle({
  double fontSize = 13,
  FontWeight fontWeight = FontWeight.w500,
  Color? color,
  double? letterSpacing,
}) {
  return TextStyle(
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color,
    letterSpacing: letterSpacing,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
}
