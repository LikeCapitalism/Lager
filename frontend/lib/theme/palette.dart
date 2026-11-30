import 'package:cupertino_ui/cupertino_ui.dart';

class LagerAccent {
  const LagerAccent(this.name, this.color);

  final String name;
  final Color color;

  bool get isLight => color.computeLuminance() > 0.5;

  Color get on => isLight ? const Color(0xFF000000) : const Color(0xFFFFFFFF);

  Color get lip {
    final hsl = HSLColor.fromColor(color);
    if (hsl.lightness < 0.2) {
      return hsl.withLightness(hsl.lightness + 0.28).toColor();
    }
    return hsl
        .withLightness((hsl.lightness - 0.14).clamp(0.0, 1.0))
        .withSaturation((hsl.saturation * 0.95).clamp(0.0, 1.0))
        .toColor();
  }

  Color get highlight => Color.lerp(color, on, 0.28)!;

  Color get soft => color.withValues(alpha: 0.14);

  @override
  bool operator ==(Object other) => other is LagerAccent && other.name == name;

  @override
  int get hashCode => name.hashCode;

  static const fallback = 'Indigo';

  static const _choices = [
    ('Mono', Color(0xFF000000), Color(0xFFFFFFFF)),
    ('Indigo', Color(0xFF5856D6), Color(0xFF5E5CE6)),
    ('Blue', Color(0xFF007AFF), Color(0xFF0A84FF)),
    ('Teal', Color(0xFF30B0C7), Color(0xFF40C8E0)),
    ('Green', Color(0xFF34C759), Color(0xFF30D158)),
    ('Orange', Color(0xFFFF9500), Color(0xFFFF9F0A)),
    ('Red', Color(0xFFFF3B30), Color(0xFFFF453A)),
    ('Pink', Color(0xFFFF2D55), Color(0xFFFF375F)),
    ('Purple', Color(0xFFAF52DE), Color(0xFFBF5AF2)),
  ];

  static List<String> get names => [for (final c in _choices) c.$1];

  static List<LagerAccent> palette(Brightness brightness) => [
    for (final (name, light, dark) in _choices)
      LagerAccent(name, brightness == Brightness.dark ? dark : light),
  ];

  static LagerAccent resolve(String name, Brightness brightness) =>
      palette(brightness).firstWhere(
        (accent) => accent.name == name,
        orElse: () => palette(brightness)[1],
      );
}

Color onColor(Color background) => background.computeLuminance() > 0.5
    ? const Color(0xFF000000)
    : const Color(0xFFFFFFFF);

class LagerTheme extends InheritedWidget {
  const LagerTheme({super.key, required this.accent, required super.child});

  final LagerAccent accent;

  static LagerAccent accentOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LagerTheme>()!.accent;

  @override
  bool updateShouldNotify(LagerTheme oldWidget) => oldWidget.accent != accent;
}
