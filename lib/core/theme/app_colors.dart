import 'package:flutter/material.dart';

/// Red Ant colour tokens — mirrors the Figma "Semantic" variable collection
/// (Brand Guidelines · 02 Colour · 2.7 Semantic tokens). Build with these,
/// never raw hex.
///
/// Every token is a getter that resolves against the Figma Light / Dark
/// modes. [dark] is set from Profile › Dark mode in `main.dart` before the
/// MaterialApp builds; the whole tree is reassembled when it flips, so
/// colours are read fresh at build time. Because they are getters, tokens
/// can't be used in `const` expressions.
abstract final class AppColors {
  /// Figma variable mode: false = Light, true = Dark.
  static bool dark = false;

  // ── Brand / action ─────────────────────────────────────────────
  /// brand/logo · brand/red-600 — logo, brand moments.
  static Color get brandLogo => const Color(0xFFAC2125);

  /// action/primary · red/600 — per the brand guide, every tap target.
  static Color get actionPrimary => const Color(0xFFDC2626);
  static Color get actionPrimaryPressed => const Color(0xFFB91C1C);
  static Color get actionPrimarySubtle => dark ? const Color(0xFF3A1216) : const Color(0xFFFEF2F2);
  static Color get actionDisabled => dark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0);

  /// Fill used by the customer-app screens for primary buttons.
  /// NOTE: the Figma screens (Buy now, Track, Checkout) use #AC2125, while the
  /// brand guide says buttons use Action Red #DC2626 and "never swap them".
  /// Change this one line to [actionPrimary] once design decides.
  /// Driver app: every primary CTA in Figma (Accept order, Sign in & Start
  /// Shift) uses Action Red #DC2626.
  static Color get buttonPrimary => actionPrimary;
  static Color get buttonPrimaryPressed => actionPrimaryPressed;

  // ── Backgrounds ────────────────────────────────────────────────
  static Color get bgCanvas => dark ? const Color(0xFF0F172A) : const Color(0xFFFFFFFF);
  static Color get bgSubtle => dark ? const Color(0xFF0B1222) : const Color(0xFFF8FAFC);
  static Color get bgMuted => dark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9);
  static Color get bgInverse => dark ? const Color(0xFF1E293B) : const Color(0xFF0F172A);
  /// bg/inverse-raised — cards on the dark dashboard header.
  static Color get bgInverseRaised => dark ? const Color(0xFF3B4A61) : const Color(0xFF1E293B);
  /// bg/emphasis — strongest contrast surface (dark chip / toast in dark mode).
  static Color get bgEmphasis => dark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
  static Color get slate700 => const Color(0xFF334155);
  static Color get slate400 => const Color(0xFF94A3B8);
  static Color get sky300 => const Color(0xFF7DD3FC);
  static Color get green400 => const Color(0xFF50CD89);
  static Color get green900 => const Color(0xFF14532D);
  static Color get red400 => const Color(0xFFF87171);
  static Color get red300 => const Color(0xFFFCA5A5);
  /// accent/violet — payouts.
  static Color get violet => dark ? const Color(0xFFA78BFA) : const Color(0xFF7C3AED);
  static Color get violetBg => dark ? const Color(0xFF2B214D) : const Color(0xFFEDE9FE);
  /// alpha/tab-active.
  static Color get tabActive => dark ? const Color(0x2EF87171) : const Color(0x1FDC2626);
  static Color get brandTint => dark ? const Color(0xFF2A1215) : const Color(0xFFFBF3F3); // brand/red-50
  static Color get brandTint2 => dark ? const Color(0xFF3A1216) : const Color(0xFFF7E1E2); // brand/red-100

  // ── Text ───────────────────────────────────────────────────────
  static Color get textPrimary => dark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
  static Color get textBody => dark ? const Color(0xFFCBD5E1) : const Color(0xFF334155);
  static Color get textSecondary => dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

  /// Placeholder only — fails AA (2.56:1) for anything users must read.
  static Color get textDisabled => dark ? const Color(0xFF475569) : const Color(0xFF94A3B8);
  static Color get textOnColor => const Color(0xFFFFFFFF);
  static Color get textLink => dark ? const Color(0xFFF87171) : actionPrimary;

  // ── Borders ────────────────────────────────────────────────────
  /// border/default — Figma dark is #1E293B; #243247 keeps cards visible on
  /// both #0F172A and #1E293B.
  static Color get borderDefault => dark ? const Color(0xFF243247) : const Color(0xFFE2E8F0);
  static Color get borderStrong => dark ? const Color(0xFF334155) : const Color(0xFFCBD5E1);

  // ── Status (strong / tint / text-on-tint 800) ─────────────────
  static Color get success => dark ? const Color(0xFF50CD89) : const Color(0xFF16A34A);
  static Color get successBg => dark ? const Color(0xFF0F2E1F) : const Color(0xFFDCFCE7);
  static Color get successText => dark ? const Color(0xFF86EFAC) : const Color(0xFF166534);
  static Color get warning => dark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
  static Color get warningBg => dark ? const Color(0xFF35260B) : const Color(0xFFFEF3C7);
  static Color get warningText => dark ? const Color(0xFFFCD34D) : const Color(0xFF92400E);
  static Color get danger => dark ? const Color(0xFFF87171) : const Color(0xFFDC2626);
  static Color get dangerBg => dark ? const Color(0xFF3A1216) : const Color(0xFFFEF2F2);
  static Color get dangerText => dark ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B);
  static Color get info => dark ? const Color(0xFF7DD3FC) : const Color(0xFF0EA5E9);
  static Color get infoBg => dark ? const Color(0xFF0B2A3F) : const Color(0xFFE0F2FE);
  static Color get infoText => dark ? const Color(0xFFBAE6FD) : const Color(0xFF075985);

  static Color get star => const Color(0xFFF59E0B);
}
