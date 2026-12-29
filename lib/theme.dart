import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

/// Greys, so the covers bring the colour. The one accent is the gold of the
/// logo's tonearm and the 3D icons: `tertiary` marks what is playing or chosen.
const gold = Color(0xFFE0AE2F);

const _light = ColorScheme.light(
  primary: Color(0xFF1C1D20),
  onPrimary: Color(0xFFFFFFFF),
  tertiary: Color(0xFF7D5B00),
  surface: Color(0xFFF2F2F2),
  onSurface: Color(0xFF1C1D20),
  onSurfaceVariant: Color(0xFF5A5C62),
  surfaceContainer: Color(0xFFE9EAEB),
  surfaceContainerHigh: Color(0xFFDFE0E2),
  outlineVariant: Color(0xFFC9CACE),
);

const _dark = ColorScheme.dark(
  primary: Color(0xFFEDEDEE),
  onPrimary: Color(0xFF1C1D20),
  tertiary: gold,
  surface: Color(0xFF17181B),
  onSurface: Color(0xFFEDEDEE),
  onSurfaceVariant: Color(0xFFA9ABB1),
  surfaceContainer: Color(0xFF202226),
  surfaceContainerHigh: Color(0xFF2C2E33),
  outlineVariant: Color(0xFF45474E),
);

final lightTheme = _theme(_light);
final darkTheme = _theme(_dark);

/// Archivo at its widest, for names and headlines.
TextStyle display(double size) => TextStyle(
  fontSize: size,
  height: 1.08,
  letterSpacing: size * -0.015,
  fontVariations: const [
    FontVariation('wght', 680),
    FontVariation('wdth', 120),
  ],
);

/// Hugeicons' free set only has outlines.
List<List<dynamic>> filled(List<List<dynamic>> icon) => [
  for (final element in icon)
    [
      element[0],
      {...element[1] as Map<String, dynamic>, 'fill': 'currentColor'},
    ],
];

final playIcon = filled(HugeIcons.strokeRoundedPlay);
final pauseIcon = filled(HugeIcons.strokeRoundedPause);

ThemeData _theme(ColorScheme colors) => ThemeData(
  colorScheme: colors,
  fontFamily: 'Archivo',
  splashFactory: InkSparkle.splashFactory,
  textTheme: const TextTheme(
    bodyLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
    bodyMedium: TextStyle(fontSize: 14, height: 1.4),
  ),
  navigationBarTheme: NavigationBarThemeData(
    backgroundColor: colors.surface,
    indicatorColor: colors.surfaceContainerHigh,
    height: 68,
    labelTextStyle: WidgetStatePropertyAll(
      TextStyle(
        fontFamily: 'Archivo',
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: colors.onSurface,
      ),
    ),
  ),
  filledButtonTheme: FilledButtonThemeData(style: _button),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: _button.copyWith(
      side: WidgetStatePropertyAll(BorderSide(color: colors.outlineVariant)),
    ),
  ),
  segmentedButtonTheme: SegmentedButtonThemeData(
    style: SegmentedButton.styleFrom(
      foregroundColor: colors.onSurface,
      selectedForegroundColor: colors.onPrimary,
      selectedBackgroundColor: colors.primary,
      side: BorderSide(color: colors.outlineVariant),
      textStyle: const TextStyle(
        fontFamily: 'Archivo',
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
    ),
  ),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: colors.surfaceContainerHigh,
    hintStyle: TextStyle(color: colors.onSurfaceVariant),
    border: const OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
      borderSide: BorderSide.none,
    ),
  ),
  chipTheme: ChipThemeData(
    showCheckmark: false,
    color: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.selected)
          ? colors.primary
          : colors.surface,
    ),
    labelStyle: TextStyle(
      fontFamily: 'Archivo',
      fontSize: 14,
      fontWeight: FontWeight.w500,
      color: WidgetStateColor.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? colors.onPrimary
            : colors.onSurface,
      ),
    ),
    side: BorderSide(color: colors.outlineVariant),
    shape: const StadiumBorder(),
  ),
);

const _button = ButtonStyle(
  minimumSize: WidgetStatePropertyAll(Size(64, 52)),
  textStyle: WidgetStatePropertyAll(
    TextStyle(fontFamily: 'Archivo', fontSize: 16, fontWeight: FontWeight.w600),
  ),
);
