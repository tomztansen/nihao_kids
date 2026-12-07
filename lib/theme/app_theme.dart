import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AppColors {
  // Brand Colors
  static const Color primaryYellow = Color(0xFFFFCA28);
  static const Color secondaryGreen = Color(0xFF285743);
  static const Color pandaBlack = Color(0xFF252C27);
  static const Color skyBlue = Color(0xFF4FC3F7);
  static const Color sweetPink = Color(0xFFFF80AB);
  static const Color coralOrange = Color(0xFFFF7043);
  static const Color backgroundLight = Color(0xFFF7F4EE);
  static const Color cardSurface = Colors.white;
  static const Color paperLine = Color(0xFFDED9CE);
  static const Color mutedInk = Color(0xFF615D53);

  static Color readableOn(Color color) {
    final luminance = color.computeLuminance();
    if (1.05 / (luminance + .05) >= 4.5) return Colors.white;
    final inkContrast = (luminance + .05) / (pandaBlack.computeLuminance() + .05);
    return inkContrast >= 4.5 ? pandaBlack : Colors.black;
  }

  // Tone Colors (Pedagogi Standar Belajar Mandarin untuk Anak)
  static const Color tone1 = Color(0xFFAA302D); // Merah (Datar / Tinggi)
  static const Color tone2 = Color(0xFF82520A); // Kuning/Oranye (Naik)
  static const Color tone3 = Color(0xFF286243); // Hijau (Turun-Naik)
  static const Color tone4 = Color(0xFF215A91); // Biru (Turun Tegas)
  static const Color toneNeutral = Color(0xFF53616A); // Abu-abu

  static Color getToneColor(int tone) {
    switch (tone) {
      case 1:
        return tone1;
      case 2:
        return tone2;
      case 3:
        return tone3;
      case 4:
        return tone4;
      default:
        return toneNeutral;
    }
  }
}

class AppTheme {
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: AppColors.backgroundLight,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.secondaryGreen,
        primary: AppColors.secondaryGreen,
        secondary: AppColors.primaryYellow,
      ),
      fontFamily: 'Roboto',
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleSpacing: 4,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        iconTheme: IconThemeData(color: AppColors.pandaBlack),
        titleTextStyle: TextStyle(
          color: AppColors.pandaBlack,
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
