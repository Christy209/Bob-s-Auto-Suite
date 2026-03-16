import 'package:flutter/material.dart';

class AppTheme {
  static ThemeData lightTheme = ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: const Color(0xFFF4F6FA), // light grey
    primaryColor: const Color(0xFF0A1D37), // NAVY BLUE
    fontFamily: 'Segoe UI',

    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFF0A1D37), // NAVY BLUE
      elevation: 1,
      titleTextStyle: TextStyle(
        color: Colors.white,
        fontSize: 18,
        fontWeight: FontWeight.w600,
      ),
      iconTheme: IconThemeData(color: Colors.white),
    ),

    colorScheme: const ColorScheme.light(
      primary: Color(0xFF0A1D37), // NAVY BLUE
      secondary: Color(0xFF1C3F60),
      surface: Colors.white,
    ),

    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: Color(0xFF0A1D37),
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    ),
  );
}
