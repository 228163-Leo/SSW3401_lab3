import 'package:flutter/material.dart';

import 'screens/home_page.dart';
import 'theme/app_palette.dart';

void main() {
  runApp(const QuizTtsApp());
}

class QuizTtsApp extends StatelessWidget {
  const QuizTtsApp({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppPalette.ttsAccent,
      primary: AppPalette.ink,
      secondary: AppPalette.quizAccent,
      surface: AppPalette.surface,
    );

    return MaterialApp(
      title: 'SSW3401 Lab 3: Quiz & TTS',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: colorScheme,
        scaffoldBackgroundColor: AppPalette.canvas,
        appBarTheme: const AppBarTheme(
          backgroundColor: AppPalette.canvas,
          foregroundColor: AppPalette.ink,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: false,
        ),
        sliderTheme: SliderThemeData(
          trackHeight: 5,
          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
          overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
          inactiveTrackColor: AppPalette.border,
        ),
      ),
      home: const HomePage(),
    );
  }
}
