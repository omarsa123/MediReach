import 'package:flutter/material.dart';

class PatientUiTheme {
  PatientUiTheme._();

  static const Color primary = Color(0xFF079B95);
  static const Color primaryDark = Color(0xFF07545B);
  static const Color background = Color(0xFFF6FAFA);
  static const Color surface = Colors.white;
  static const Color text = Color(0xFF18383B);
  static const Color muted = Color(0xFF829294);
  static const Color border = Color(0xFFE6EEEE);
  static const Color softPrimary = Color(0xFFE7F6F4);
  static const Color warning = Color(0xFFF2A93B);

  static ThemeData get theme => ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: background,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primary,
          primary: primary,
          surface: surface,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: background,
          foregroundColor: text,
          elevation: 0,
          centerTitle: false,
        ),
        fontFamily: null,
      );
}
