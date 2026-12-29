import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/quiz_question.dart';
import '../theme/app_palette.dart';

/// SSW3401 Lab Task 3: Interactive Quiz Module with Integrated TTS Narration.
///
/// Functional architecture references the Week 10 Quiz & Week 11 TTS tutorials:
/// 1. Stateful quiz engine managing active index, selection, and answer lock
/// 2. Bounds-safe index progression with segmented progress indicator
/// 3. Automated score calculation, best-score persistence, and clean reset
/// 4. On-device Text-to-Speech (flutter_tts) narration of quiz questions
///    with Play/Stop controls and dynamic speech-rate adjustment
/// 5. Clean TTS resource disposal inside State.dispose()
class QuizPage extends StatefulWidget {
  final List<QuizQuestion> questions;

  const QuizPage({
    super.key,
    this.questions = kSsw3401QuizQuestions,
  });

  @override
  State<QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends State<QuizPage> {
  static const String _bestScoreKey = 'ssw3401_lab3_quiz_best_score';

  final FlutterTts _flutterTts = FlutterTts();

  int _currentIndex = 0;
  int _score = 0;
  int _bestScore = 0;
  int? _selectedOptionIndex;
  bool _hasSubmittedAnswer = false;
  bool _isQuizCompleted = false;
  bool _isFinishing = false;

  bool _isSpeaking = false;
  double _speechRate = 0.5;

  late List<int?> _userAnswers;

  List<QuizQuestion> get _questions => widget.questions;

  @override
  void initState() {
    super.initState();
    _userAnswers = List<int?>.filled(_questions.length, null);
    _loadBestScore();
    _initTts();
  }

  Future<void> _initTts() async {
    try {
      await _flutterTts.awaitSpeakCompletion(true);
      await _flutterTts.setLanguage('en-US');
      await _flutterTts.setSpeechRate(_speechRate);
      await _flutterTts.setPitch(1.0);
      await _flutterTts.setVolume(1.0);

      _flutterTts.setStartHandler(() {
        if (!mounted) return;
        setState(() => _isSpeaking = true);
      });

      _flutterTts.setCompletionHandler(() {
        if (!mounted) return;
        setState(() => _isSpeaking = false);
      });

      _flutterTts.setCancelHandler(() {
        if (!mounted) return;
        setState(() => _isSpeaking = false);
      });

      _flutterTts.setErrorHandler((_) {
        if (!mounted) return;
        setState(() => _isSpeaking = false);
      });
    } catch (_) {
      // Ignore platform channel errors in headless test environments.
    }
  }

  Future<void> _speakCurrentQuestion() async {
    if (_questions.isEmpty || _currentIndex >= _questions.length) return;

    final script = _questions[_currentIndex].buildNarrationScript(
      _currentIndex + 1,
    );

    try {
      await _flutterTts.stop();
      await _flutterTts.setSpeechRate(_speechRate);
      if (mounted) {
        setState(() => _isSpeaking = true);
      }
      await _flutterTts.speak(script);
    } catch (_) {
      if (mounted) {
        setState(() => _isSpeaking = false);
      }
    }
  }

  Future<void> _stopSpeaking() async {
    try {
      await _flutterTts.stop();
    } catch (_) {
      // Ignore stop failures during teardown/tests.
    }
    if (mounted) {
      setState(() => _isSpeaking = false);
    }
  }

  Future<void> _updateSpeechRate(double rate) async {
    setState(() => _speechRate = rate);
    try {
      await _flutterTts.setSpeechRate(rate);
    } catch (_) {}
  }

  @override
  void dispose() {
    // Stop any active TTS narration cleanly when leaving the quiz screen.
    unawaited(_flutterTts.stop().catchError((_) {}));
    super.dispose();
  }

  Future<void> _loadBestScore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedBest = prefs.getInt(_bestScoreKey) ?? 0;
      if (mounted) {
        setState(() => _bestScore = savedBest);
      }
    } catch (_) {
      // Ignore storage read failures in environments without SharedPreferences.
    }
  }

  Future<void> _saveBestScoreIfHigher(int score) async {
    if (score <= _bestScore) return;
    if (mounted) {
      setState(() => _bestScore = score);
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_bestScoreKey, score);
    } catch (_) {
      // Ignore storage write failures.
    }
  }

  void _selectOption(int index) {
    if (_hasSubmittedAnswer || _isQuizCompleted) return;
    final optionsLength = _questions[_currentIndex].options.length;
    if (index < 0 || index >= optionsLength) return;

    setState(() {
      _selectedOptionIndex = index;
    });
  }

  void _submitCurrentAnswer() {
    if (_selectedOptionIndex == null || _hasSubmittedAnswer) return;
    if (_currentIndex >= _questions.length) return;

    final currentQuestion = _questions[_currentIndex];
    final isCorrect = _selectedOptionIndex == currentQuestion.correctIndex;

    setState(() {
      _hasSubmittedAnswer = true;
      _userAnswers[_currentIndex] = _selectedOptionIndex;
      if (isCorrect) {
        _score++;
      }
    });
  }

  Future<void> _nextQuestionOrFinish() async {
    if (_isFinishing) return;

    await _stopSpeaking();
    if (!mounted) return;

    if (_currentIndex + 1 < _questions.length) {
      setState(() {
        _currentIndex++;
        _selectedOptionIndex = null;
        _hasSubmittedAnswer = false;
      });
    } else {
      _isFinishing = true;
      await _saveBestScoreIfHigher(_score);
      if (mounted) {
        setState(() {
          _isQuizCompleted = true;
          _isFinishing = false;
        });
      }
    }
  }

  void _resetQuiz() {
    unawaited(_stopSpeaking());
    setState(() {
      _currentIndex = 0;
      _score = 0;
      _selectedOptionIndex = null;
      _hasSubmittedAnswer = false;
      _isQuizCompleted = false;
      _isFinishing = false;
      _userAnswers = List<int?>.filled(_questions.length, null);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.canvas,
      appBar: AppBar(
        backgroundColor: AppPalette.canvas,
        foregroundColor: AppPalette.ink,
        title: const Text(
          'Interactive Quiz',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        actions: [
          if (!_isQuizCompleted)
            Center(
              child: Container(
                margin: const EdgeInsets.only(right: 4),
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppPalette.ink,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Score: $_score',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Restart Quiz',
            onPressed: _resetQuiz,
          ),
        ],
      ),
      body: _questions.isEmpty
          ? const Center(child: Text('No quiz questions available.'))
          : (_isQuizCompleted ? _buildSummaryView() : _buildQuizView()),
    );
  }

  Widget _buildQuizView() {
    final question = _questions[_currentIndex];
    final isLastQuestion = _currentIndex == _questions.length - 1;

    return SafeArea(
      child: Column(
        children: [
          _buildSegmentedProgress(question.topic),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildQuestionCard(question),
                  const SizedBox(height: 16),
                  ...List.generate(question.options.length, (index) {
                    return _buildOptionTile(
                      index: index,
                      text: question.options[index],
                      correctIndex: question.correctIndex,
                    );
                  }),
                  if (_hasSubmittedAnswer) ...[
                    const SizedBox(height: 12),
                    _buildFeedbackBox(question),
                  ],
                ],
              ),
            ),
          ),
          _buildBottomActionDock(isLastQuestion),
        ],
      ),
    );
  }

  Widget _buildSegmentedProgress(String topic) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'Question ${_currentIndex + 1} of ${_questions.length}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                  color: AppPalette.ink,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppPalette.quizAccentSoft,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: AppPalette.quizAccent.withValues(alpha: 0.3),
                  ),
                ),
                child: Text(
                  topic,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppPalette.quizAccent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: List.generate(_questions.length, (index) {
              Color segColor;
              if (index < _currentIndex) {
                final answered = _userAnswers[index];
                segColor = answered == _questions[index].correctIndex
                    ? AppPalette.success
                    : AppPalette.error.withValues(alpha: 0.75);
              } else if (index == _currentIndex) {
                segColor = AppPalette.quizAccent;
              } else {
                segColor = AppPalette.border;
              }
              return Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  height: 6,
                  margin: EdgeInsets.only(
                    right: index == _questions.length - 1 ? 0 : 5,
                  ),
                  decoration: BoxDecoration(
                    color: segColor,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildQuestionCard(QuizQuestion question) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppPalette.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppPalette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            question.question,
            style: const TextStyle(
              fontSize: 17.5,
              fontWeight: FontWeight.w700,
              height: 1.4,
              color: AppPalette.ink,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            decoration: BoxDecoration(
              color: AppPalette.canvas,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppPalette.border),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Icon(
                      _isSpeaking
                          ? Icons.graphic_eq_rounded
                          : Icons.volume_up_rounded,
                      size: 18,
                      color: _isSpeaking
                          ? AppPalette.success
                          : AppPalette.ttsAccent,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _isSpeaking ? 'Speaking question...' : 'Voice Narration',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: _isSpeaking
                              ? AppPalette.success
                              : AppPalette.ink,
                        ),
                      ),
                    ),
                    _buildCompactVoicePill(
                      icon: Icons.play_arrow_rounded,
                      label: 'Read',
                      color: AppPalette.ttsAccent,
                      background: AppPalette.ttsAccentSoft,
                      onPressed: _speakCurrentQuestion,
                    ),
                    const SizedBox(width: 6),
                    _buildCompactVoicePill(
                      icon: Icons.stop_rounded,
                      label: 'Stop',
                      color: AppPalette.error,
                      background: AppPalette.errorSoft,
                      onPressed: _isSpeaking ? _stopSpeaking : null,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Text(
                      'Rate',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppPalette.inkMuted,
                      ),
                    ),
                    Expanded(
                      child: Slider(
                        value: _speechRate,
                        min: 0.1,
                        max: 1.0,
                        divisions: 9,
                        activeColor: AppPalette.ttsAccent,
                        label: '${_speechRate.toStringAsFixed(1)}x',
                        onChanged: _updateSpeechRate,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppPalette.surface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppPalette.border),
                      ),
                      child: Text(
                        '${_speechRate.toStringAsFixed(1)}x',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'monospace',
                          color: AppPalette.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactVoicePill({
    required IconData icon,
    required String label,
    required Color color,
    required Color background,
    required VoidCallback? onPressed,
  }) {
    final enabled = onPressed != null;
    return Material(
      color: enabled ? background : AppPalette.surfaceMuted,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: enabled ? color : AppPalette.inkMuted.withValues(alpha: 0.5),
              ),
              const SizedBox(width: 3),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: enabled
                      ? color
                      : AppPalette.inkMuted.withValues(alpha: 0.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOptionTile({
    required int index,
    required String text,
    required int correctIndex,
  }) {
    final bool isSelected = _selectedOptionIndex == index;
    final bool isCorrectOption = index == correctIndex;

    Color borderColor = AppPalette.border;
    Color fillColor = AppPalette.surface;
    Color badgeColor = AppPalette.canvas;
    Color badgeTextColor = AppPalette.ink;
    IconData? statusIcon;
    Color? statusColor;

    if (!_hasSubmittedAnswer) {
      if (isSelected) {
        borderColor = AppPalette.quizAccent;
        fillColor = AppPalette.quizAccentSoft;
        badgeColor = AppPalette.quizAccent;
        badgeTextColor = Colors.white;
        statusIcon = Icons.radio_button_checked_rounded;
        statusColor = AppPalette.quizAccent;
      } else {
        statusIcon = Icons.radio_button_unchecked_rounded;
        statusColor = AppPalette.border;
      }
    } else {
      if (isCorrectOption) {
        borderColor = AppPalette.success;
        fillColor = AppPalette.successSoft;
        badgeColor = AppPalette.success;
        badgeTextColor = Colors.white;
        statusIcon = Icons.check_circle_rounded;
        statusColor = AppPalette.success;
      } else if (isSelected) {
        borderColor = AppPalette.error;
        fillColor = AppPalette.errorSoft;
        badgeColor = AppPalette.error;
        badgeTextColor = Colors.white;
        statusIcon = Icons.cancel_rounded;
        statusColor = AppPalette.error;
      }
    }

    final letter = String.fromCharCode(65 + index);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10.0),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _hasSubmittedAnswer ? null : () => _selectOption(index),
          borderRadius: BorderRadius.circular(16),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: fillColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: borderColor,
                width: isSelected || (_hasSubmittedAnswer && isCorrectOption)
                    ? 1.8
                    : 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: badgeColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    letter,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: badgeTextColor,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    text,
                    style: const TextStyle(
                      fontSize: 14.5,
                      height: 1.35,
                      fontWeight: FontWeight.w500,
                      color: AppPalette.ink,
                    ),
                  ),
                ),
                if (statusIcon != null) ...[
                  const SizedBox(width: 8),
                  Icon(statusIcon, color: statusColor, size: 20),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFeedbackBox(QuizQuestion question) {
    final isCorrect = _selectedOptionIndex == question.correctIndex;
    final accent = isCorrect ? AppPalette.success : AppPalette.warning;
    final bg = isCorrect ? AppPalette.successSoft : AppPalette.warningSoft;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border(
          left: BorderSide(color: accent, width: 4),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isCorrect ? Icons.check_circle_outline : Icons.info_outline,
            color: accent,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isCorrect ? 'Correct!' : 'Incorrect Answer',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    color: accent,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  question.explanation,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: AppPalette.ink,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomActionDock(bool isLastQuestion) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
      decoration: const BoxDecoration(
        color: AppPalette.surface,
        border: Border(top: BorderSide(color: AppPalette.border)),
      ),
      child: SizedBox(
        width: double.infinity,
        height: 50,
        child: _hasSubmittedAnswer
            ? ElevatedButton.icon(
                onPressed: _isFinishing ? null : _nextQuestionOrFinish,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppPalette.ink,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: Icon(
                  isLastQuestion
                      ? Icons.insights_rounded
                      : Icons.arrow_forward_rounded,
                ),
                label: Text(
                  isLastQuestion ? 'View Score Summary' : 'Next Question',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              )
            : ElevatedButton.icon(
                onPressed:
                    _selectedOptionIndex == null ? null : _submitCurrentAnswer,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppPalette.quizAccent,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: AppPalette.surfaceMuted,
                  disabledForegroundColor: AppPalette.inkMuted,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.check_rounded),
                label: const Text(
                  'Check Answer',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
      ),
    );
  }

  Widget _buildSummaryView() {
    final total = _questions.length;
    final ratio = total == 0 ? 0.0 : _score / total;
    final percentage = (ratio * 100).round();

    String gradeLabel;
    Color gradeColor;

    if (percentage >= 80) {
      gradeLabel = 'Excellent Mastery!';
      gradeColor = AppPalette.success;
    } else if (percentage >= 50) {
      gradeLabel = 'Good Effort!';
      gradeColor = AppPalette.warning;
    } else {
      gradeLabel = 'Keep Practicing!';
      gradeColor = AppPalette.error;
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: AppPalette.ink,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              children: [
                SizedBox(
                  width: 112,
                  height: 112,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CircularProgressIndicator(
                        value: ratio,
                        strokeWidth: 9,
                        backgroundColor: Colors.white.withValues(alpha: 0.12),
                        valueColor: AlwaysStoppedAnimation<Color>(gradeColor),
                        strokeCap: StrokeCap.round,
                      ),
                      Center(
                        child: Text(
                          '$percentage%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  gradeLabel,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: gradeColor == AppPalette.success
                        ? const Color(0xFF6EE7B7)
                        : (gradeColor == AppPalette.warning
                            ? const Color(0xFFFCD34D)
                            : const Color(0xFFFCA5A5)),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  '$_score / $total Correct ($percentage%)',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: _buildStatBox(
                        label: 'Best Score',
                        value: '$_bestScore / $total',
                        icon: Icons.emoji_events_rounded,
                        iconColor: const Color(0xFFFBBF24),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildStatBox(
                        label: 'Incorrect',
                        value: '${total - _score}',
                        icon: Icons.close_rounded,
                        iconColor: const Color(0xFFF87171),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: _resetQuiz,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppPalette.quizAccent,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.replay_rounded),
                    label: const Text(
                      'Retake Quiz',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const Text(
            'Answer Review',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppPalette.ink,
            ),
          ),
          const SizedBox(height: 10),
          ...List.generate(_questions.length, (index) {
            final q = _questions[index];
            final selected = _userAnswers[index];
            final isCorrect = selected == q.correctIndex;
            final accent = isCorrect ? AppPalette.success : AppPalette.error;

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: AppPalette.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppPalette.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: isCorrect
                              ? AppPalette.successSoft
                              : AppPalette.errorSoft,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Q${index + 1}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: accent,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          q.question,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            height: 1.35,
                            color: AppPalette.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Your Answer: ${selected != null ? q.options[selected] : "None"}',
                    style: TextStyle(
                      fontSize: 13,
                      color: accent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (!isCorrect)
                    Padding(
                      padding: const EdgeInsets.only(top: 3.0),
                      child: Text(
                        'Correct Answer: ${q.options[q.correctIndex]}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppPalette.success,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  const SizedBox(height: 6),
                  Text(
                    q.explanation,
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.4,
                      color: AppPalette.inkMuted,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildStatBox({
    required String label,
    required String value,
    required IconData icon,
    required Color iconColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: iconColor),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(fontSize: 11, color: Colors.white60),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
