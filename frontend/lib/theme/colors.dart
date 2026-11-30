import 'package:cupertino_ui/cupertino_ui.dart';

abstract final class LagerColors {
  static const spectrum = [
    Color(0xFFFF3B30),
    Color(0xFFFF9500),
    Color(0xFFFFCC00),
    Color(0xFF34C759),
    Color(0xFF007AFF),
    Color(0xFF5856D6),
    Color(0xFFAF52DE),
  ];

  static const success = Color(0xFF30D158);
  static const warning = Color(0xFFFF9500);
  static const danger = Color(0xFFFF453A);
  static const orange = Color(0xFFFF9500);
  static const blue = Color(0xFF007AFF);
  static const green = Color(0xFF34C759);
  static const teal = Color(0xFF30B0C7);
  static const purple = Color(0xFFAF52DE);
  static const pink = Color(0xFFFF2D55);
  static const indigo = Color(0xFF5856D6);

  static const card = CupertinoDynamicColor.withBrightness(
    color: Color(0xFFFFFFFF),
    darkColor: Color(0xFF111113),
  );
  static const cardBorder = CupertinoDynamicColor.withBrightness(
    color: Color(0xFFE5E5EA),
    darkColor: Color(0xFF2C2C2E),
  );
  static const cardLip = CupertinoDynamicColor.withBrightness(
    color: Color(0xFFD8D8DD),
    darkColor: Color(0xFF242426),
  );
  static const field = CupertinoDynamicColor.withBrightness(
    color: Color(0xFFF2F2F7),
    darkColor: Color(0xFF1C1C1E),
  );

  static const mono = 'Menlo';
  static const monoFallback = [
    'SF Mono',
    'Consolas',
    'DejaVu Sans Mono',
    'Roboto Mono',
    'monospace',
  ];
}

BoxDecoration cardDecoration(BuildContext context, {double radius = 16}) =>
    BoxDecoration(
      color: LagerColors.card.resolveFrom(context),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: LagerColors.cardBorder.resolveFrom(context),
        width: 2,
      ),
      boxShadow: [
        BoxShadow(
          color: LagerColors.cardLip.resolveFrom(context),
          offset: const Offset(0, 3),
        ),
      ],
    );
