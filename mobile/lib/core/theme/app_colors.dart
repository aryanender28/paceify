import 'package:flutter/material.dart';

/// Paceify palette from the Stitch design system: warm ivory paper, charcoal ink, muted cobalt.
class AppColors {
  const AppColors._();

  static const background = Color(0xFFF6F5F0); // light-surface
  static const surface =
      Color(0xFFFFFFFF); // surface-bright: cards, inputs, bars
  static const surfaceMuted = Color(0xFFF2F1EC); // surface-container-low
  static const surfaceHigh =
      Color(0xFFE3E3DE); // surface-container-high: tracks
  static const border = Color(0xFFE3E3DE); // outline-variant: hairlines
  static const outline =
      Color(0xFF747871); // icons and control borders, never small text

  static const ink = Color(0xFF252923);
  static const inkMuted = Color(0xFF5C6058);
  // Stitch's outline (#747871) is 4.1:1 on ivory; this step keeps small text at 4.5:1.
  static const inkFaint = Color(0xFF6B6F68);

  static const accent = Color(0xFF3A608E); // primary
  static const accentDeep =
      Color(0xFF00315B); // on-primary-container: pressed states
  static const accentSoft = Color(0xFFEAF1FF); // primary-container
  static const cobalt = Color(0xFF5479A8); // muted cobalt: brand mark, fills
  static const cobaltSoft = Color(0xFFD3E4FF);

  static const success = Color(0xFF2F6B4F);
  static const successSoft = Color(0xFFE8F2EC);
  static const warning = Color(0xFF8A5A19);
  static const warningSoft = Color(0xFFFDF3E4);
  static const danger = Color(0xFFBA1A1A);
  static const dangerSoft = Color(0xFFFCEDEB);
}
