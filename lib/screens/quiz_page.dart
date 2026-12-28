import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/quiz_question.dart';

/// SSW3401 Lab Task 3: Interactive Quiz Module with Integrated TTS Narration.
///
/// Demonstrates:
/// 1. Stateful quiz engine managing active index, selection, and answer lock
/// 2. Bounds-safe index progression with LinearProgressIndicator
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
      appBar: AppBar(
        title: const Text('Interactive Quiz'),
        backgroundColor: Colors.purple.shade800,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.restart_alt),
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
    final progress = (_currentIndex + 1) / _questions.length;
    final isLastQuestion = _currentIndex == _questions.length - 1;

    return SafeArea(
      child: Column(
        children: [
          _buildProgressHeader(question.topic, progress),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildQuestionCard(question),
                  const SizedBox(height: 14),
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
          _buildBottomActionBar(isLastQuestion),
        ],
      ),
    );
  }

  Widget _buildQuestionCard(QuizQuestion question) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              question.question,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                height: 1.35,
              ),
            ),
            const Divider(height: 22),
            Row(
              children: [
                Icon(
                  _isSpeaking ? Icons.graphic_eq : Icons.record_voice_over,
                  size: 18,
                  color: _isSpeaking
                      ? Colors.green.shade700
                      : Colors.cyan.shade800,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _isSpeaking ? 'Reading question...' : 'Question Narration',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _isSpeaking
                          ? Colors.green.shade800
                          : Colors.cyan.shade900,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: _speakCurrentQuestion,
                  icon: const Icon(Icons.play_arrow, size: 18),
                  label: const Text('Read'),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.cyan.shade800,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
                TextButton.icon(
                  onPressed: _isSpeaking ? _stopSpeaking : null,
                  icon: const Icon(Icons.stop, size: 18),
                  label: const Text('Stop'),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.red.shade700,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Icon(Icons.speed, size: 16, color: Colors.cyan.shade800),
                const SizedBox(width: 6),
                const Text(
                  'Rate',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                Expanded(
                  child: Slider(
                    value: _speechRate,
                    min: 0.1,
                    max: 1.0,
                    divisions: 9,
                    activeColor: Colors.cyan.shade800,
                    label: '${_speechRate.toStringAsFixed(1)}x',
                    onChanged: _updateSpeechRate,
                  ),
                ),
                Text(
                  '${_speechRate.toStringAsFixed(1)}x',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'monospace',
                    color: Colors.cyan.shade900,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProgressHeader(String topic, double progress) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      color: Colors.purple.shade50,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(
                'Question ${_currentIndex + 1} of ${_questions.length}',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: Colors.purple.shade900,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.purple.shade100,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      topic,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Colors.purple.shade900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.purple.shade800,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'Score: $_score',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: Colors.purple.shade100,
              color: Colors.purple.shade700,
            ),
          ),
        ],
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

    Color borderColor = Colors.grey.shade300;
    Color fillColor = Colors.white;
    Color badgeColor = Colors.grey.shade200;
    Color badgeTextColor = Colors.black87;
    IconData? trailingIcon;
    Color? trailingColor;

    if (!_hasSubmittedAnswer) {
      if (isSelected) {
        borderColor = Colors.purple.shade700;
        fillColor = Colors.purple.shade50;
        badgeColor = Colors.purple.shade700;
        badgeTextColor = Colors.white;
      }
    } else {
      if (isCorrectOption) {
        borderColor = Colors.green.shade600;
        fillColor = Colors.green.shade50;
        badgeColor = Colors.green.shade700;
        badgeTextColor = Colors.white;
        trailingIcon = Icons.check_circle;
        trailingColor = Colors.green.shade700;
      } else if (isSelected) {
        borderColor = Colors.red.shade600;
        fillColor = Colors.red.shade50;
        badgeColor = Colors.red.shade700;
        badgeTextColor = Colors.white;
        trailingIcon = Icons.cancel;
        trailingColor = Colors.red.shade700;
      }
    }

    final letter = String.fromCharCode(65 + index);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10.0),
      child: InkWell(
        onTap: _hasSubmittedAnswer ? null : () => _selectOption(index),
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: fillColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: borderColor,
              width: isSelected || (_hasSubmittedAnswer && isCorrectOption)
                  ? 2
                  : 1,
            ),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 15,
                backgroundColor: badgeColor,
                child: Text(
                  letter,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: badgeTextColor,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  text,
                  style: const TextStyle(fontSize: 15, height: 1.3),
                ),
              ),
              if (trailingIcon != null) ...[
                const SizedBox(width: 8),
                Icon(trailingIcon, color: trailingColor, size: 22),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeedbackBox(QuizQuestion question) {
    final isCorrect = _selectedOptionIndex == question.correctIndex;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isCorrect ? Colors.green.shade50 : Colors.orange.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isCorrect ? Colors.green.shade300 : Colors.orange.shade300,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isCorrect ? Icons.lightbulb : Icons.info_outline,
            color: isCorrect ? Colors.green.shade800 : Colors.orange.shade900,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isCorrect ? 'Correct!' : 'Incorrect Answer',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isCorrect
                        ? Colors.green.shade900
                        : Colors.orange.shade900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  question.explanation,
                  style: const TextStyle(fontSize: 13, color: Colors.black87),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomActionBar(bool isLastQuestion) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.grey.shade200)),
      ),
      child: SizedBox(
        width: double.infinity,
        height: 48,
        child: _hasSubmittedAnswer
            ? ElevatedButton.icon(
                onPressed: _isFinishing ? null : _nextQuestionOrFinish,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.purple.shade800,
                  foregroundColor: Colors.white,
                ),
                icon: Icon(
                  isLastQuestion ? Icons.summarize : Icons.arrow_forward,
                ),
                label: Text(
                  isLastQuestion ? 'View Score Summary' : 'Next Question',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              )
            : ElevatedButton.icon(
                onPressed:
                    _selectedOptionIndex == null ? null : _submitCurrentAnswer,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal.shade700,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.check),
                label: const Text(
                  'Check Answer',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
      ),
    );
  }

  Widget _buildSummaryView() {
    final total = _questions.length;
    final percentage = ((_score / total) * 100).round();

    String gradeLabel;
    Color gradeColor;
    IconData gradeIcon;

    if (percentage >= 80) {
      gradeLabel = 'Excellent Mastery!';
      gradeColor = Colors.green.shade700;
      gradeIcon = Icons.emoji_events;
    } else if (percentage >= 50) {
      gradeLabel = 'Good Effort!';
      gradeColor = Colors.orange.shade800;
      gradeIcon = Icons.thumb_up_alt;
    } else {
      gradeLabel = 'Keep Practicing!';
      gradeColor = Colors.red.shade700;
      gradeIcon = Icons.school;
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            elevation: 3,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 34,
                    backgroundColor: gradeColor.withValues(alpha: 0.14),
                    child: Icon(gradeIcon, size: 38, color: gradeColor),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    gradeLabel,
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                      color: gradeColor,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '$_score / $total Correct ($percentage%)',
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: [
                      Chip(
                        avatar: const Icon(
                          Icons.star,
                          size: 16,
                          color: Colors.amber,
                        ),
                        label: Text('Best Score: $_bestScore / $total'),
                      ),
                      Chip(
                        avatar: const Icon(
                          Icons.close,
                          size: 16,
                          color: Colors.redAccent,
                        ),
                        label: Text('Incorrect: ${total - _score}'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: _resetQuiz,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.purple.shade800,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(46),
                    ),
                    icon: const Icon(Icons.replay),
                    label: const Text('Retake Quiz'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Answer Review',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          ...List.generate(_questions.length, (index) {
            final q = _questions[index];
            final selected = _userAnswers[index];
            final isCorrect = selected == q.correctIndex;

            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(
                  color:
                      isCorrect ? Colors.green.shade200 : Colors.red.shade200,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          isCorrect ? Icons.check_circle : Icons.cancel,
                          color: isCorrect ? Colors.green : Colors.red,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Q${index + 1}. ${q.question}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Your Answer: ${selected != null ? q.options[selected] : "None"}',
                      style: TextStyle(
                        fontSize: 13,
                        color: isCorrect
                            ? Colors.green.shade800
                            : Colors.red.shade800,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (!isCorrect)
                      Padding(
                        padding: const EdgeInsets.only(top: 2.0),
                        child: Text(
                          'Correct Answer: ${q.options[q.correctIndex]}',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.green.shade800,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    const SizedBox(height: 6),
                    Text(
                      q.explanation,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
