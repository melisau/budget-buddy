import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'i18n.dart';

const brand = Color(0xFF4258D5);
const income = Color(0xFF1F7D64);
const expense = Color(0xFFC23B3B);

/// The dark card behind the total balance, the same in both themes.
const heroGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF1A2747), Color(0xFF3954AC)],
);

// Reachable inside the extension, where the getters hide the constants.
const _income = income;
const _expense = expense;

/// The few colors that differ between light and dark mode.
class _Palette {
  const _Palette({
    required this.ink,
    required this.muted,
    required this.line,
    required this.page,
    required this.surface,
    required this.soft,
    required this.primary,
  });

  final Color ink;
  final Color muted;
  final Color line;
  final Color page;
  final Color surface;
  final Color soft;
  final Color primary;
}

const _light = _Palette(
  ink: Color(0xFF17213C),
  // The web's muted gray: 4.5:1 on white, unlike the earlier #737C91.
  muted: Color(0xFF5F6982),
  line: Color(0xFFE3E6EE),
  page: Color(0xFFF6F7FB),
  surface: Colors.white,
  soft: Color(0xFFE9ECF4),
  primary: brand,
);

// The brand blue is lightened on dark surfaces so text and icons stay readable.
const _dark = _Palette(
  ink: Color(0xFFE8EBF4),
  muted: Color(0xFF9AA3B8),
  line: Color(0xFF2C3448),
  page: Color(0xFF0F1420),
  surface: Color(0xFF181F2E),
  soft: Color(0xFF232B3D),
  primary: Color(0xFF8193F0),
);

/// Theme-aware colors for widgets: `context.ink`, `context.muted`, ...
extension AppColors on BuildContext {
  _Palette get _palette =>
      Theme.of(this).brightness == Brightness.dark ? _dark : _light;
  Color get ink => _palette.ink;
  Color get muted => _palette.muted;
  Color get line => _palette.line;
  Color get page => _palette.page;
  Color get surface => _palette.surface;
  Color get soft => _palette.soft;
  Color get accent => _palette.primary;
  Color get income => Theme.of(this).brightness == Brightness.dark
      ? const Color(0xFF4FCFAB)
      : _income;
  Color get expense => Theme.of(this).brightness == Brightness.dark
      ? const Color(0xFFF08A8A)
      : _expense;

  /// Chart tooltip background (text on it is white). In dark mode it sits a
  /// step above the cards, so it does not disappear into them.
  Color get tooltip => Theme.of(this).brightness == Brightness.dark
      ? const Color(0xFF39435C)
      : const Color(0xFF17213C);
}

/// The type scale: every text size in the app should be one of these.
/// Screens move onto it one at a time (Overview first).
abstract final class TypeScale {
  /// Chart axes, badges, fine print.
  static const double caption = 12;

  /// Secondary text, notes, list subtitles.
  static const double body = 14;

  /// Primary text, card and row titles.
  static const double bodyLarge = 16;

  /// Section titles.
  static const double title = 20;

  /// Screen headlines.
  static const double headline = 28;

  /// The single headline number of a screen (e.g. total balance).
  static const double display = 34;
}

ThemeData buildTheme([Brightness brightness = Brightness.light]) {
  final p = brightness == Brightness.dark ? _dark : _light;
  final fieldBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    // 3:1 against the page, so a field edge is visible (WCAG 1.4.11).
    borderSide: BorderSide(
      color: brightness == Brightness.dark
          ? const Color(0xFF66718C)
          : const Color(0xFF868FA4),
    ),
  );
  return ThemeData(
    useMaterial3: true,
    // Bundled in assets/fonts/inter, so the app matches the website.
    fontFamily: 'Inter',
    brightness: brightness,
    colorScheme: ColorScheme.fromSeed(
      seedColor: brand,
      brightness: brightness,
      primary: p.primary,
      onPrimary: brightness == Brightness.dark
          ? Color(0xFF0F1420)
          : Colors.white,
      surface: p.surface,
      onSurface: p.ink,
      onSurfaceVariant: p.muted,
      outlineVariant: p.line,
    ),
    scaffoldBackgroundColor: p.page,
    appBarTheme: AppBarTheme(
      // Status and navigation bar icons follow the mode.
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: brightness == Brightness.dark
            ? Brightness.light
            : Brightness.dark,
        statusBarBrightness: brightness,
        systemNavigationBarColor: p.surface,
        systemNavigationBarIconBrightness: brightness == Brightness.dark
            ? Brightness.light
            : Brightness.dark,
      ),
      backgroundColor: p.page,
      foregroundColor: p.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: p.ink,
        fontSize: 24,
        fontWeight: FontWeight.w800,
      ),
    ),
    cardTheme: CardThemeData(
      color: p.surface,
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: p.line),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surface,
      border: fieldBorder,
      enabledBorder: fieldBorder,
      focusedBorder: fieldBorder.copyWith(
        borderSide: BorderSide(color: p.primary, width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    ),
    navigationBarTheme: NavigationBarThemeData(backgroundColor: p.surface),
    dividerTheme: DividerThemeData(color: p.line, space: 1, thickness: 1),
    listTileTheme: ListTileThemeData(iconColor: p.muted, textColor: p.ink),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        side: BorderSide(color: p.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: p.surface),
    dialogTheme: DialogThemeData(backgroundColor: p.surface),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
  );
}

String currencySymbol(String currency) =>
    const {'TRY': '₺', 'EUR': '€', 'USD': r'$', 'GBP': '£'}[currency] ??
    currency;

String money(num value, [String currency = 'TRY']) {
  return NumberFormat.currency(
    locale: I18n.locale,
    symbol: currencySymbol(currency),
    decimalDigits: 2,
  ).format(value);
}

String shortDate(String iso) {
  final date = DateTime.tryParse(iso);
  return date == null
      ? iso
      : DateFormat('d MMM yyyy', I18n.locale).format(date);
}

/// Reads 1250, 1.250, 1.250,50, 1250,5 and 1,250.50. A single dot or comma
/// followed by exactly three digits separates thousands. Null for anything
/// unclear, such as more than two decimals. The web has the same rules in
/// `lib/finance/amount.ts`.
double? parseAmount(String input) {
  final text = input.replaceAll(RegExp(r'\s'), '');
  final match = RegExp(r'^(-?)(\d[\d.,]*|[.,]\d{1,2})$').firstMatch(text);
  if (match == null) return null;
  final sign = match.group(1)!, body = match.group(2)!;
  final last = body.lastIndexOf(RegExp('[.,]'));
  if (last == -1) return double.parse(text);
  final separator = body[last], other = separator == '.' ? ',' : '.';
  bool grouped(String value, String mark) =>
      RegExp('^[1-9]\\d{0,2}(\\$mark\\d{3})+\$').hasMatch(value);
  if (!body.contains(other) && grouped(body, separator)) {
    return double.parse('$sign${body.replaceAll(separator, '')}');
  }
  final whole = body.substring(0, last), decimals = body.substring(last + 1);
  if (!RegExp(r'^\d{1,2}$').hasMatch(decimals)) return null;
  if (whole.isNotEmpty &&
      !RegExp(r'^\d+$').hasMatch(whole) &&
      !grouped(whole, other)) {
    return null;
  }
  final digits = whole.replaceAll(other, '');
  return double.parse('$sign${digits.isEmpty ? '0' : digits}.$decimals');
}

/// Days that get a date label on a day-by-day chart: one a week, counted
/// from the 1st (1, 8, 15, 22, 29), like the web's thinned axis.
bool isWeekTick(String iso) {
  final date = DateTime.tryParse(iso);
  return date != null && (date.day - 1) % 7 == 0;
}

/// The axis label for [iso] on a day-by-day chart, such as "8 Ara", or an
/// empty string on the days in between.
String weekTickLabel(String iso) => isWeekTick(iso)
    ? DateFormat('d MMM', I18n.locale).format(DateTime.parse(iso))
    : '';

String monthLabel(String month) {
  final date = DateTime.tryParse('$month-01');
  return date == null ? month : DateFormat('MMM', I18n.locale).format(date);
}

String categoryLabel(String name) =>
    {
      'Housing': t('Konut'),
      'Groceries': t('Market'),
      'Dining': t('Yeme içme'),
      'Transport': t('Ulaşım'),
      'Utilities': t('Faturalar'),
      'Health': t('Sağlık'),
      'Education': t('Eğitim'),
      'Entertainment': t('Eğlence'),
      'Shopping': t('Alışveriş'),
      'Subscriptions': t('Abonelikler'),
      'Personal care': t('Kişisel bakım'),
      'Travel': t('Seyahat'),
      'Insurance': t('Sigorta'),
      'Debt payments': t('Borç ödemeleri'),
      'Gifts': t('Hediyeler'),
      'Other expenses': t('Diğer giderler'),
      'Salary': t('Maaş'),
      'Freelance income': t('Serbest gelir'),
      'Investment income': t('Yatırım geliri'),
      'Gift income': t('Hediye geliri'),
      'Other income': t('Diğer gelirler'),
      'Uncategorized': t('Kategorisiz'),
    }[name] ??
    name;
