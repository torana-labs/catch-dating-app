import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/foundations/catch_fonts.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:material_ui/material_ui.dart';

/// Catch Material theme, independent of app features and providers.
abstract final class CatchTheme {
  /// The SDK's dialogs and pickers float, as a sheet and a menu do.
  static const _floatingShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(CatchRadius.xl)),
  );

  static final light = _build(CatchTokens.light, Brightness.light);

  static final dark = _build(CatchTokens.dark, Brightness.dark);

  /// Our own colors under every name Material has for one. What the SDK draws
  /// for us reads them here: a spinner, the date and time pickers, the buttons
  /// of a question, the handles of selected text. Without this they show colors
  /// Material makes up from a seed.
  static ColorScheme _colorScheme(CatchTokens t, Brightness brightness) =>
      ColorScheme(
        brightness: brightness,
        // Ink is the one action color and the color of what is chosen. The
        // containers of primary and tertiary are left out, so they are ink too.
        primary: t.primary,
        onPrimary: t.onPrimary,
        secondary: t.primary,
        onSecondary: t.onPrimary,
        secondaryContainer: t.track,
        onSecondaryContainer: t.ink,
        error: t.danger,
        onError: t.onPrimary,
        errorContainer: t.tintCoral,
        onErrorContainer: t.deepCoral,
        surface: t.ground,
        onSurface: t.ink,
        onSurfaceVariant: t.ink2,
        // What floats has the fill of our own floating blocks.
        surfaceContainerLow: t.nested,
        surfaceContainer: t.nested,
        surfaceContainerHigh: t.nested,
        surfaceContainerHighest: t.tile,
        outline: t.controlLine,
        outlineVariant: t.line,
        scrim: t.scrim,
        surfaceTint: Colors.transparent,
      );

  static ThemeData _build(CatchTokens tokens, Brightness brightness) {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: _colorScheme(tokens, brightness),
    );
    final textTheme = CatchTextStyles.materialTextTheme(base.textTheme, tokens);
    final controlBorder = CatchBorder.resolve(
      tokens,
      CatchBorderRole.control,
    ).side;
    final focusBorder = CatchBorder.resolve(tokens, CatchBorderRole.focus).side;
    final pressedTint = tokens.ink.withValues(
      alpha: CatchOpacity.controlOverlayPressed,
    );
    final hoverTint = tokens.ink.withValues(
      alpha: CatchOpacity.controlOverlayHover,
    );
    final overlayTint = WidgetStateProperty<Color?>.fromMap({
      WidgetState.pressed: pressedTint,
      WidgetState.hovered: hoverTint,
      WidgetState.focused: hoverTint,
    });
    final separatorBorder = CatchBorder.resolve(
      tokens,
      CatchBorderRole.separator,
    );

    return base.copyWith(
      // Platform system font as the app-wide function/body baseline, tuned to
      // Catch's semantic scale so Material fallbacks do not flatten hierarchy.
      textTheme: textTheme,

      scaffoldBackgroundColor: tokens.bg,

      // Every press is a flat tint of the ink at the system's strengths. These
      // reach the SDK's own controls (date picker, checkbox, icon and text
      // buttons), which otherwise paint a heavy grey and a ripple.
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      highlightColor: pressedTint,
      hoverColor: hoverTint,
      focusColor: hoverTint,
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(overlayColor: overlayTint),
      ),

      // Register the active Catch design tokens as a ThemeExtension so any
      // widget can call CatchTokens.of(context) to read exact design values.
      extensions: <ThemeExtension<dynamic>>[tokens],

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tokens.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(CatchRadius.sm),
          borderSide: controlBorder,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(CatchRadius.sm),
          borderSide: controlBorder,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(CatchRadius.sm),
          borderSide: focusBorder,
        ),
        hintStyle: textTheme.bodyLarge?.copyWith(color: tokens.ink3),
        labelStyle: textTheme.labelLarge?.copyWith(color: tokens.ink2),
      ),

      dialogTheme: const DialogThemeData(shape: _floatingShape),
      bottomSheetTheme: const BottomSheetThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(CatchRadius.xl),
          ),
        ),
      ),
      timePickerTheme: const TimePickerThemeData(shape: _floatingShape),

      // The picker's header has a fixed height, which only holds a headline of
      // this size once the phone's text is made larger.
      datePickerTheme: DatePickerThemeData(
        shape: _floatingShape,
        headerHeadlineStyle: textTheme.headlineMedium,
        toggleButtonTextStyle: textTheme.labelMedium,
      ),

      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: tokens.primary,
          foregroundColor: tokens.primaryInk,
          minimumSize: const Size(double.infinity, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(CatchRadius.button),
          ),
          // No color — the button's state-aware foregroundColor wins.
          textStyle: CatchFonts.sans(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            height: 1,
          ),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: tokens.primary,
          side: controlBorder,
          minimumSize: const Size(double.infinity, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(CatchRadius.button),
          ),
          textStyle: CatchFonts.sans(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            height: 1,
          ),
        ),
      ),

      appBarTheme: AppBarTheme(
        centerTitle: true,
        scrolledUnderElevation: 0,
        backgroundColor: tokens.bg,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: CatchFonts.sans(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          height: 1.18,
          color: tokens.ink,
        ),
        iconTheme: IconThemeData(color: tokens.ink),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: tokens.primary,
          textStyle: CatchFonts.sans(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            height: 1.2,
          ),
        ).copyWith(overlayColor: overlayTint),
      ),

      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(tokens.surface),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        ),
      ),

      menuButtonTheme: MenuButtonThemeData(
        style: ButtonStyle(
          textStyle: WidgetStatePropertyAll(
            CatchFonts.sans(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              height: 1.3,
              color: tokens.ink,
            ),
          ),
        ),
      ),

      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: tokens.surface,
        indicatorColor: tokens.primarySoft,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(color: tokens.primary);
          }
          return IconThemeData(color: tokens.ink3);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return CatchFonts.sans(
            fontSize: 11,
            height: 1.2,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? tokens.primary : tokens.ink3,
          );
        }),
      ),

      dividerTheme: DividerThemeData(
        color: separatorBorder.color,
        thickness: separatorBorder.width,
      ),

      cardTheme: CardThemeData(
        color: tokens.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CatchRadius.md),
        ),
        elevation: 0,
      ),

      chipTheme: ChipThemeData(
        backgroundColor: tokens.raised,
        selectedColor: tokens.primarySoft,
        labelStyle: CatchFonts.sans(
          fontSize: 13,
          height: 1.2,
          fontWeight: FontWeight.w600,
          color: tokens.ink,
        ),
        side: controlBorder,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CatchRadius.pill),
        ),
      ),
    );
  }
}
