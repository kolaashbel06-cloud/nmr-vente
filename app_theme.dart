import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Thème courant (clair / sombre), conservé après fermeture de l'application.
final ValueNotifier<ThemeMode> themeMode = ValueNotifier(ThemeMode.dark);

Future<void> loadThemeMode() async {
  final prefs = await SharedPreferences.getInstance();
  themeMode.value =
      prefs.getString('theme_mode') == 'light' ? ThemeMode.light : ThemeMode.dark;
}

Future<void> setThemeMode(ThemeMode mode) async {
  themeMode.value = mode;
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString('theme_mode', mode == ThemeMode.light ? 'light' : 'dark');
}

/// Palette maximaliste : couleurs vives, dégradés, contrastes forts.
class Brand {
  static const violet = Color(0xFF7C3AED);
  static const magenta = Color(0xFFEC4899);
  static const orange = Color(0xFFF97316);
  static const cyan = Color(0xFF06B6D4);
  static const yellow = Color(0xFFFACC15);

  static const hero = LinearGradient(
    colors: [violet, magenta, orange],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const accents = [violet, magenta, orange, cyan, yellow];
}

class AppTheme {
  static ThemeData get dark => _build(Brightness.dark);
  static ThemeData get light => _build(Brightness.light);

  static ThemeData _build(Brightness b) {
    final isDark = b == Brightness.dark;
    final scheme = ColorScheme.fromSeed(seedColor: Brand.violet, brightness: b)
        .copyWith(
      primary: Brand.violet,
      secondary: Brand.magenta,
      tertiary: Brand.orange,
      surface: isDark ? const Color(0xFF1A1030) : Colors.white,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor:
          isDark ? const Color(0xFF0B0616) : const Color(0xFFFFF4E6),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: isDark ? const Color(0xFF140B26) : Colors.white,
        indicatorColor: Brand.magenta.withAlpha(70),
        labelTextStyle: WidgetStateProperty.all(
          const TextStyle(fontWeight: FontWeight.w800, fontSize: 11),
        ),
      ),
    );
  }
}
