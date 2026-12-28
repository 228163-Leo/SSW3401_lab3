import 'package:flutter/material.dart';

import 'screens/home_page.dart';

void main() {
  runApp(const QuizTtsApp());
}

class QuizTtsApp extends StatelessWidget {
  const QuizTtsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SSW3401 Lab 3: Quiz & TTS',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}
