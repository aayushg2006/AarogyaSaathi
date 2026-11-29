/// Spacing, radius and size tokens. Use these, not magic numbers.
abstract final class AsSpace {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
  static const page = 20.0; // horizontal page padding
}

abstract final class AsRadius {
  static const sm = 8.0;
  static const md = 14.0; // cards
  static const pill = 100.0;
}

abstract final class AsSize {
  static const minTap =
      56.0; // elderly-friendly touch target (Material min is 48)
  static const micButton = 76.0;
  static const bottomBar = 72.0;
}
