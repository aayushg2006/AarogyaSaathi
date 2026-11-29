import 'package:material_ui/material_ui.dart';

/// Aarogya-Saathi palette — "khadi paper and neel ink".
/// Warm, flat, quiet. See docs/DESIGN_SYSTEM.md before adding colours.
abstract final class AsColors {
  // Surfaces
  static const paper = Color(
    0xFFFAF6EF,
  ); // app background, like unbleached khadi
  static const card = Color(
    0xFFFFFDF8,
  ); // raised surface (no shadow; border instead)
  static const sunken = Color(0xFFF2ECE1); // input fields, pressed states
  static const line = Color(0xFFE6DCCB); // 1px borders and dividers

  // Ink
  static const ink = Color(0xFF1F2A30); // primary text
  static const inkSoft = Color(0xFF55616A); // secondary text
  static const inkFaint = Color(0xFF8A939A); // hints, disabled

  // Brand
  static const neel = Color(0xFF26387A); // indigo — primary actions, headers
  static const neelTint = Color(0xFFE7EAF5);
  static const haldi = Color(0xFFD9961A); // turmeric — the mic, focus, "today"
  static const haldiTint = Color(0xFFFBF0D9);

  // Status (always paired with an icon + word, never colour alone)
  static const neem = Color(0xFF2F6B4F); // done / confirmed
  static const neemTint = Color(0xFFE3EFE8);
  static const mitti = Color(
    0xFFB0583C,
  ); // terracotta — needs attention / unclear
  static const mittiTint = Color(0xFFF7E6DF);
  static const sindoor = Color(0xFFAD2A1F); // emergency only
  static const sindoorTint = Color(0xFFF9E2DF);
  static const mor = Color(0xFF0E6E73); // peacock teal — information, links
  static const morTint = Color(0xFFDDEFEF);
}
