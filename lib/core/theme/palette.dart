import 'package:material_ui/material_ui.dart';

/// All colors of one theme.
class PaletteData {
  final bool isLight;
  final Color bg, bgDeep, sheet, surface, field, fieldSel, raised, line;
  final Color text, textSec, textDim, onAccent;
  final Color red, yellow, green;
  final Color glassTop, glassBottom, glassBorder;

  const PaletteData({
    required this.isLight,
    required this.bg,
    required this.bgDeep,
    required this.sheet,
    required this.surface,
    required this.field,
    required this.fieldSel,
    required this.raised,
    required this.line,
    required this.text,
    required this.textSec,
    required this.textDim,
    required this.onAccent,
    required this.red,
    required this.yellow,
    required this.green,
    required this.glassTop,
    required this.glassBottom,
    required this.glassBorder,
  });

  static const dark = PaletteData(
    isLight: false,
    bg: Color(0xFF121212),
    bgDeep: Color(0xFF0B0B0C),
    sheet: Color(0xFF121212),
    surface: Color(0xFF19191A),
    field: Color(0xFF1A1A1D),
    fieldSel: Color(0xFF242427),
    raised: Color(0xFF262628),
    line: Color(0xFF29292D),
    text: Color(0xFFF5F5F5),
    textSec: Color(0xFFA1A1AA),
    textDim: Color(0xFF66666E),
    onAccent: Color(0xFF0B0B0C),
    red: Color(0xFFFF7777),
    yellow: Color(0xFFFBBF24),
    green: Color(0xFF64D9A0),
    glassTop: Color(0x99262628),
    glassBottom: Color(0x8019191A),
    glassBorder: Color(0x1FFFFFFF),
  );

  static const light = PaletteData(
    isLight: true,
    bg: Color(0xFFEDEDF1),
    bgDeep: Color(0xFFFFFFFF),
    // Sheets sit slightly darker than the page so the white fields inside
    // them stand out clearly.
    sheet: Color(0xFFE8E8EE),
    surface: Color(0xFFFFFFFF),
    field: Color(0xFFFFFFFF),
    fieldSel: Color(0xFFDCDCE3),
    raised: Color(0xFFE2E2E8),
    line: Color(0xFFD9D9E0),
    text: Color(0xFF0E0E10),
    textSec: Color(0xFF58585F),
    textDim: Color(0xFF85858E),
    onAccent: Color(0xFFFFFFFF),
    red: Color(0xFFE5484D),
    yellow: Color(0xFFD99A00),
    green: Color(0xFF1FAE73),
    glassTop: Color(0xB3FFFFFF),
    glassBottom: Color(0xA6EDEDF1),
    glassBorder: Color(0x14000000),
  );
}

/// The active palette. Pages read `P.xxx`; changing the theme swaps
/// [current] (see AppSettings) and the tree is rebuilt once.
abstract final class P {
  static PaletteData current = PaletteData.dark;

  static bool get light => current.isLight;
  static void setLight(bool value) =>
      current = value ? PaletteData.light : PaletteData.dark;

  static Color get bg => current.bg;
  static Color get bgDeep => current.bgDeep;
  static Color get sheet => current.sheet;
  static Color get surface => current.surface;
  static Color get field => current.field;
  static Color get fieldSel => current.fieldSel;
  static Color get raised => current.raised;
  static Color get line => current.line;
  static Color get text => current.text;
  static Color get textSec => current.textSec;
  static Color get textDim => current.textDim;
  static Color get onAccent => current.onAccent;
  static Color get red => current.red;
  static Color get yellow => current.yellow;
  static Color get green => current.green;
  static Color get glassTop => current.glassTop;
  static Color get glassBottom => current.glassBottom;
  static Color get glassBorder => current.glassBorder;

  /// Primary action fill (white on dark, black on light).
  static Color get accent => current.text;

  /// Subtle overlay: white on dark, black on light.
  static Color ov(double alpha) =>
      (light ? Colors.black : Colors.white).withValues(alpha: alpha);
}
