import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ssw3401_lab3_quiz_tts/main.dart';
import 'package:ssw3401_lab3_quiz_tts/models/quiz_question.dart';
import 'package:ssw3401_lab3_quiz_tts/screens/quiz_page.dart';
import 'package:ssw3401_lab3_quiz_tts/screens/tts_page.dart';

void main() {
  const MethodChannel ttsChannel = MethodChannel('flutter_tts');
  final List<MethodCall> recordedTtsCalls = <MethodCall>[];

  setUp(() {
    recordedTtsCalls.clear();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ttsChannel, (MethodCall call) async {
      recordedTtsCalls.add(call);
      if (call.method == 'getLanguages') {
        return <String>['en-US', 'ms-MY'];
      }
      return 1;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ttsChannel, null);
  });

  test('QuizQuestion.buildNarrationScript formats question and options', () {
    final script = kSsw3401QuizQuestions.first.buildNarrationScript(1);

    expect(script, contains('Question 1.'));
    expect(script, contains('Option A: initState()'));
    expect(script, contains('Option B: setState()'));
  });

  testWidgets('HomePage renders Quiz and TTS modules', (tester) async {
    await tester.pumpWidget(const QuizTtsApp());

    expect(find.text('SSW3401 Lab Task 3'), findsOneWidget);
    expect(find.text('Interactive Knowledge Quiz'), findsOneWidget);
    expect(find.text('Text-to-Speech (TTS) Studio'), findsOneWidget);
  });

  testWidgets(
    'QuizPage progresses cleanly, calculates score, and resets with zero residual state',
    (tester) async {
      const sampleQuestions = [
        QuizQuestion(
          topic: 'State',
          question: 'Which method triggers a StatefulWidget rebuild?',
          options: ['initState()', 'setState()'],
          correctIndex: 1,
          explanation: 'setState() schedules a rebuild.',
        ),
        QuizQuestion(
          topic: 'Lifecycle',
          question: 'Where should controllers be released?',
          options: ['dispose()', 'build()'],
          correctIndex: 0,
          explanation: 'Release resources inside dispose().',
        ),
      ];

      await tester.pumpWidget(
        const MaterialApp(home: QuizPage(questions: sampleQuestions)),
      );
      await tester.pumpAndSettle();

      // Question 1 initial state
      expect(find.text('Question 1 of 2'), findsOneWidget);
      expect(find.text('Score: 0'), findsOneWidget);

      // Select correct option (B: setState()) and check answer
      await tester.tap(find.text('setState()'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Check Answer'));
      await tester.pumpAndSettle();

      expect(find.text('Score: 1'), findsOneWidget);
      expect(find.text('Correct!'), findsOneWidget);

      // Advance to Question 2
      await tester.tap(find.text('Next Question'));
      await tester.pumpAndSettle();

      expect(find.text('Question 2 of 2'), findsOneWidget);
      expect(find.text('Score: 1'), findsOneWidget);

      // Select wrong option (B: build()) and check answer
      await tester.tap(find.text('build()'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Check Answer'));
      await tester.pumpAndSettle();

      expect(find.text('Score: 1'), findsOneWidget);
      expect(find.text('Incorrect Answer'), findsOneWidget);

      // Complete quiz and verify summary UI
      await tester.tap(find.text('View Score Summary'));
      await tester.pumpAndSettle();

      expect(find.text('1 / 2 Correct (50%)'), findsOneWidget);
      expect(find.text('Good Effort!'), findsOneWidget);
      expect(find.text('Answer Review'), findsOneWidget);

      // Retake quiz and confirm clean reset
      await tester.tap(find.text('Retake Quiz'));
      await tester.pumpAndSettle();

      expect(find.text('Question 1 of 2'), findsOneWidget);
      expect(find.text('Score: 0'), findsOneWidget);
      expect(find.text('Correct!'), findsNothing);
      expect(find.text('Check Answer'), findsOneWidget);
    },
  );

  testWidgets('QuizPage triggers TTS speak and stops cleanly on dispose', (
    tester,
  ) async {
    await tester.pumpWidget(const QuizTtsApp());
    await tester.tap(find.text('Start Quiz'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Read'));
    await tester.pump();
    expect(
      recordedTtsCalls.any((call) => call.method == 'speak'),
      isTrue,
    );

    recordedTtsCalls.clear();

    // Navigate back to HomePage -> triggers QuizPage.dispose() -> flutterTts.stop()
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(
      recordedTtsCalls.any((call) => call.method == 'stop'),
      isTrue,
    );
  });

  testWidgets(
    'TtsPage adjusts speech rate, speaks presets, and stops cleanly on dispose',
    (tester) async {
      await tester.pumpWidget(const QuizTtsApp());
      await tester.ensureVisible(find.text('Open TTS Studio'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open TTS Studio'));
      await tester.pumpAndSettle();

      expect(find.byType(TtsPage), findsOneWidget);
      expect(find.text('Narration Text'), findsOneWidget);

      // Scroll to and adjust speech rate slider
      final speechRateSlider = find.byType(Slider).first;
      await tester.ensureVisible(speechRateSlider);
      await tester.pumpAndSettle();
      recordedTtsCalls.clear();
      await tester.drag(speechRateSlider, const Offset(120, 0));
      await tester.pumpAndSettle();

      expect(
        recordedTtsCalls.any((call) => call.method == 'setSpeechRate'),
        isTrue,
      );

      // Tap Quiz Narration preset
      await tester.ensureVisible(find.text('Quiz Narration'));
      await tester.tap(find.text('Quiz Narration'));
      await tester.pump();

      expect(
        recordedTtsCalls.any((call) => call.method == 'speak'),
        isTrue,
      );

      recordedTtsCalls.clear();

      // Navigate back -> triggers TtsPage.dispose() -> flutterTts.stop()
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(
        recordedTtsCalls.any((call) => call.method == 'stop'),
        isTrue,
      );
      expect(find.text('SSW3401 Lab Task 3'), findsOneWidget);
    },
  );
}
