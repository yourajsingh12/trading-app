import 'package:flutter/material.dart';

/// Semantic trading colours, available via `context.trade`.
@immutable
class TradeColors extends ThemeExtension<TradeColors> {
  const TradeColors({
    required this.profit,
    required this.loss,
    required this.buy,
    required this.sell,
    required this.flashUp,
    required this.flashDown,
    required this.muted,
    required this.divider,
    required this.surfaceAlt,
  });

  final Color profit;
  final Color loss;
  final Color buy;
  final Color sell;
  final Color flashUp;
  final Color flashDown;
  final Color muted;
  final Color divider;
  final Color surfaceAlt;

  Color forSign(int sign) => sign > 0 ? profit : (sign < 0 ? loss : muted);

  static const light = TradeColors(
    profit: Color(0xFF14A06B),
    loss: Color(0xFFDF514C),
    buy: Color(0xFF4184F3),
    sell: Color(0xFFFF5722),
    flashUp: Color(0x3314A06B),
    flashDown: Color(0x33DF514C),
    muted: Color(0xFF8A8F98),
    divider: Color(0xFFEDEFF2),
    surfaceAlt: Color(0xFFF6F7F9),
  );

  static const dark = TradeColors(
    profit: Color(0xFF2FC28A),
    loss: Color(0xFFF2625D),
    buy: Color(0xFF5A96F5),
    sell: Color(0xFFFF6D3A),
    flashUp: Color(0x442FC28A),
    flashDown: Color(0x44F2625D),
    muted: Color(0xFF8B929C),
    divider: Color(0xFF262A30),
    surfaceAlt: Color(0xFF1A1D22),
  );

  @override
  TradeColors copyWith() => this;

  @override
  TradeColors lerp(TradeColors? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return TradeColors(
      profit: l(profit, other.profit),
      loss: l(loss, other.loss),
      buy: l(buy, other.buy),
      sell: l(sell, other.sell),
      flashUp: l(flashUp, other.flashUp),
      flashDown: l(flashDown, other.flashDown),
      muted: l(muted, other.muted),
      divider: l(divider, other.divider),
      surfaceAlt: l(surfaceAlt, other.surfaceAlt),
    );
  }
}

extension TradeThemeX on BuildContext {
  TradeColors get trade => Theme.of(this).extension<TradeColors>()!;
  TextTheme get text => Theme.of(this).textTheme;
}

/// Tabular (fixed-width) digits so prices don't jiggle horizontally as they
/// tick — essential for dense, fast-updating numeric UIs.
const List<FontFeature> tabularFigures = [FontFeature.tabularFigures()];

abstract final class AppTheme {
  static const _brand = Color(0xFF387ED1);

  static ThemeData light() => _build(
        brightness: Brightness.light,
        background: Colors.white,
        surface: Colors.white,
        onSurface: const Color(0xFF1F2328),
        trade: TradeColors.light,
      );

  static ThemeData dark() => _build(
        brightness: Brightness.dark,
        background: const Color(0xFF101215),
        surface: const Color(0xFF15181C),
        onSurface: const Color(0xFFE6E8EB),
        trade: TradeColors.dark,
      );

  static ThemeData _build({
    required Brightness brightness,
    required Color background,
    required Color surface,
    required Color onSurface,
    required TradeColors trade,
  }) {
    final scheme = ColorScheme.fromSeed(
      seedColor: _brand,
      brightness: brightness,
    ).copyWith(primary: _brand, surface: surface, onSurface: onSurface);

    final base = ThemeData(useMaterial3: true, colorScheme: scheme, brightness: brightness);
    final text = base.textTheme.apply(bodyColor: onSurface, displayColor: onSurface);

    return base.copyWith(
      scaffoldBackgroundColor: background,
      extensions: [trade],
      textTheme: text,
      dividerTheme: DividerThemeData(color: trade.divider, thickness: 1, space: 1),
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: onSurface,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        titleTextStyle: text.titleLarge?.copyWith(fontWeight: FontWeight.w600, fontSize: 20),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: _brand.withValues(alpha: 0.12),
        height: 64,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(
            fontSize: 11.5,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w500,
            color: s.contains(WidgetState.selected) ? _brand : trade.muted,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(color: s.contains(WidgetState.selected) ? _brand : trade.muted),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: trade.surfaceAlt,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: trade.divider),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: _brand, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: trade.loss),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: trade.loss, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(50),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: 0.4),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        side: BorderSide(color: trade.divider),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      ),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    );
  }
}
