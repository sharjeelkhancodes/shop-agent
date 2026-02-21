import 'package:flutter/material.dart';

class AppTheme {
  // Define our brand colors
  static const Color primaryColor = Color(0xFF2D7DD2); // Vibrant blue
  static const Color secondaryColor = Color(0xFF38AECC); // Teal accent
  static const Color accentColor = Color(0xFF81D2C7); // Light teal
  static const Color backgroundLight = Color(
    0xFFF5F9FF,
  ); // Light blue-tinted white
  static const Color textDark = Color(0xFF353D4A); // Dark blue-gray
  static const Color white = Colors.white;

  static ThemeData get lightTheme {
    return ThemeData(
      colorScheme: ColorScheme.light(
        primary: primaryColor,
        secondary: secondaryColor,
        surface: white,
        surfaceContainer: backgroundLight,
        onPrimary: white,
        onSecondary: white,
        onSurface: textDark,
        onSurfaceVariant: textDark,
      ),
      scaffoldBackgroundColor: backgroundLight,
      appBarTheme: const AppBarTheme(
        backgroundColor: primaryColor,
        foregroundColor: white,
        elevation: 0,
        centerTitle: true,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryColor,
          foregroundColor: white,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
          ),
          elevation: 2,
        ),
      ),
      textTheme: const TextTheme(
        displayLarge: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.bold,
          color: textDark,
        ),
        displayMedium: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: textDark,
        ),
        bodyLarge: TextStyle(fontSize: 18, color: textDark),
        bodyMedium: TextStyle(fontSize: 16, color: textDark),
      ),
      useMaterial3: true,
    );
  }
}
