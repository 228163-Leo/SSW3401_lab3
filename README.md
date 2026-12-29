# SSW3401 Lab Task 3: Interactive Quiz & Text-to-Speech (TTS) Module

A Flutter application built for **SSW3401 Mobile Application Development (Week 11)** featuring a stateful multi-question quiz engine and accessible on-device Text-to-Speech narration using `flutter_tts`.

## Features

1. **Interactive Knowledge Quiz (`lib/screens/quiz_page.dart`)**
   - Structured `QuizQuestion` model (`lib/models/quiz_question.dart`) with 8 SSW3401 course questions.
   - Stateful index progression (`Question X of 8` + `LinearProgressIndicator`), answer validation, instant explanation feedback, and out-of-bounds / double-submit protection.
   - Final score summary screen with percentage grading, `SharedPreferences` best-score persistence, question-by-question answer review, and instant clean reset (`Retake Quiz`).
   - Built-in question narration (`Read` / `Stop` + Speech Rate slider) powered by `flutter_tts`.

2. **Text-to-Speech Studio (`lib/screens/tts_page.dart`)**
   - Custom narration text input with live word-by-word progress highlighting.
   - Working `Speak`, `Pause`, and `Stop` controls.
   - Dynamic `Speech Rate`, `Voice Pitch`, and `Volume` sliders plus on-device `Language / Locale` selector.
   - Quick accessible narration presets (`Accessibility Welcome`, `Quiz Narration`, `Navigation Alert`, `Bahasa Melayu`).

3. **Resource Lifecycle Management**
   - Both `QuizPage` and `TtsPage` are launched via `Navigator.push` from `HomePage`.
   - Navigating away triggers `State.dispose()`, which immediately calls `FlutterTts.stop()` (and disposes `TextEditingController` in `TtsPage`) to stop audio cleanly and prevent memory leaks.

## Project Structure

```text
lib/
├── main.dart                  # Material 3 app entry point & custom theme
├── models/
│   └── quiz_question.dart     # QuizQuestion model + 8-question SSW3401 bank
├── screens/
│   ├── home_page.dart         # Module launcher hub
│   ├── quiz_page.dart         # Stateful quiz engine + score summary + question TTS
│   └── tts_page.dart          # Full flutter_tts studio with sliders & presets
└── theme/
    └── app_palette.dart       # Shared Warm Studio color & surface tokens
test/
└── widget_test.dart           # Automated unit & widget tests (quiz, TTS, dispose)
```

## Running & Testing

```bash
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter run
```
