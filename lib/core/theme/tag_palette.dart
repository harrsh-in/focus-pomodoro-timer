/// The colours a tag can have, stored as ARGB ints. Preset tags use them too.
abstract final class TagPalette {
  /// Near-white, so it is drawn with `AppColors.accentFocus` to stay visible
  /// in both themes (see `AppColors.tag`).
  static const neutral = 0xFFF4F4F5;
  static const blue = 0xFF38BDF8;
  static const violet = 0xFFA78BFA;
  static const green = 0xFF34D399;
  static const amber = 0xFFFBBF24;
  static const red = 0xFFF87171;

  /// In picker order, with the name screen readers speak.
  static const choices = <({int hex, String name})>[
    (hex: neutral, name: 'Neutral'),
    (hex: blue, name: 'Blue'),
    (hex: violet, name: 'Violet'),
    (hex: green, name: 'Green'),
    (hex: amber, name: 'Amber'),
    (hex: red, name: 'Red'),
  ];
}
