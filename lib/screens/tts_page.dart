import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../theme/app_palette.dart';

enum TtsPlaybackState { stopped, playing, paused }

/// SSW3401 Lab Task 3: Text-to-Speech (TTS) Studio.
///
/// Functional architecture references the Week 11 TTS tutorial:
/// 1. Initializing FlutterTts and binding lifecycle callbacks (start, completion, pause, progress, error)
/// 2. Synthesizing accessible spoken audio narration via speak(), pause(), and stop()
/// 3. Live rate, pitch, and volume sliders (setSpeechRate, setPitch, setVolume)
/// 4. Language / locale discovery and selection (getLanguages, setLanguage)
/// 5. Live word-by-word spoken progress highlighting for accessibility feedback
/// 6. Proper TTS and TextEditingController cleanup in dispose()
class TtsPage extends StatefulWidget {
  const TtsPage({super.key});

  @override
  State<TtsPage> createState() => _TtsPageState();
}

class _TtsPageState extends State<TtsPage> {
  final FlutterTts _flutterTts = FlutterTts();
  final TextEditingController _textController = TextEditingController(
    text:
        'Welcome to SSW3401 Mobile Application Development. Text-to-Speech helps make mobile interfaces accessible for every user.',
  );

  static const List<Map<String, String>> _sampleScripts = [
    {
      'label': 'Accessibility Welcome',
      'text':
          'Welcome to SSW3401 Mobile Application Development. Text-to-Speech helps make mobile interfaces accessible for every user.',
    },
    {
      'label': 'Quiz Narration',
      'text':
          'Question 1: Which method notifies Flutter that internal state has changed and triggers a UI rebuild? Option A: initState. Option B: setState.',
    },
    {
      'label': 'Navigation Alert',
      'text':
          'Your assignment data has been saved locally and synchronized with Cloud Firestore.',
    },
    {
      'label': 'Bahasa Melayu',
      'text':
          'Selamat datang ke makmal SSW3401 Pembangunan Aplikasi Mudah Alih.',
    },
  ];

  TtsPlaybackState _ttsState = TtsPlaybackState.stopped;
  double _speechRate = 0.5;
  double _pitch = 1.0;
  double _volume = 1.0;

  List<String> _availableLanguages = ['en-US'];
  String _selectedLanguage = 'en-US';

  String _currentWord = '';
  int _highlightStart = 0;
  int _highlightEnd = 0;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _initTts();
  }

  Future<void> _initTts() async {
    try {
      await _flutterTts.awaitSpeakCompletion(true);
      await _flutterTts.setSpeechRate(_speechRate);
      await _flutterTts.setPitch(_pitch);
      await _flutterTts.setVolume(_volume);

      _flutterTts.setStartHandler(() {
        if (!mounted) return;
        setState(() {
          _ttsState = TtsPlaybackState.playing;
          _statusMessage = null;
        });
      });

      _flutterTts.setCompletionHandler(() {
        if (!mounted) return;
        setState(() {
          _ttsState = TtsPlaybackState.stopped;
          _currentWord = '';
          _highlightStart = 0;
          _highlightEnd = 0;
        });
      });

      _flutterTts.setCancelHandler(() {
        if (!mounted) return;
        setState(() {
          _ttsState = TtsPlaybackState.stopped;
          _currentWord = '';
          _highlightStart = 0;
          _highlightEnd = 0;
        });
      });

      _flutterTts.setPauseHandler(() {
        if (!mounted) return;
        setState(() => _ttsState = TtsPlaybackState.paused);
      });

      _flutterTts.setContinueHandler(() {
        if (!mounted) return;
        setState(() => _ttsState = TtsPlaybackState.playing);
      });

      _flutterTts.setProgressHandler(
        (String text, int start, int end, String word) {
          if (!mounted) return;
          setState(() {
            _currentWord = word;
            _highlightStart = start;
            _highlightEnd = end;
          });
        },
      );

      _flutterTts.setErrorHandler((dynamic msg) {
        if (!mounted) return;
        setState(() {
          _ttsState = TtsPlaybackState.stopped;
          _statusMessage = 'TTS Engine Error: $msg';
        });
      });

      await _loadAvailableLanguages();
    } catch (e) {
      if (mounted) {
        setState(() {
          _statusMessage = 'TTS initialization note: $e';
        });
      }
    }
  }

  Future<void> _loadAvailableLanguages() async {
    try {
      final dynamic result = await _flutterTts.getLanguages;
      if (result is List && result.isNotEmpty) {
        final langs = result
            .map((e) => e.toString())
            .where((e) => e.trim().isNotEmpty)
            .toSet()
            .toList()
          ..sort();

        if (langs.isNotEmpty && mounted) {
          setState(() {
            _availableLanguages = langs;
            if (!langs.contains(_selectedLanguage)) {
              _selectedLanguage = langs.contains('en-US')
                  ? 'en-US'
                  : langs.first;
            }
          });
          await _flutterTts.setLanguage(_selectedLanguage);
        }
      }
    } catch (_) {
      // Keep default ['en-US'] fallback when running without platform channel.
    }
  }

  Future<void> _speak([String? overrideText]) async {
    final text = (overrideText ?? _textController.text).trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter text to synthesize speech.')),
      );
      return;
    }

    try {
      await _flutterTts.setLanguage(_selectedLanguage);
      await _flutterTts.setSpeechRate(_speechRate);
      await _flutterTts.setPitch(_pitch);
      await _flutterTts.setVolume(_volume);
      await _flutterTts.speak(text);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not start TTS: $e'),
          backgroundColor: AppPalette.error,
        ),
      );
    }
  }

  Future<void> _pause() async {
    try {
      final result = await _flutterTts.pause();
      if (result == 1 && mounted) {
        setState(() => _ttsState = TtsPlaybackState.paused);
      }
    } catch (_) {
      // Some platforms do not support pause; stop instead.
      await _stop();
    }
  }

  Future<void> _stop() async {
    try {
      await _flutterTts.stop();
    } catch (_) {
      // Ignore stop failures during teardown/tests.
    }
    if (mounted) {
      setState(() {
        _ttsState = TtsPlaybackState.stopped;
        _currentWord = '';
        _highlightStart = 0;
        _highlightEnd = 0;
      });
    }
  }

  Future<void> _updateSpeechRate(double rate) async {
    setState(() => _speechRate = rate);
    try {
      await _flutterTts.setSpeechRate(rate);
    } catch (_) {}
  }

  Future<void> _updatePitch(double pitch) async {
    setState(() => _pitch = pitch);
    try {
      await _flutterTts.setPitch(pitch);
    } catch (_) {}
  }

  Future<void> _updateVolume(double volume) async {
    setState(() => _volume = volume);
    try {
      await _flutterTts.setVolume(volume);
    } catch (_) {}
  }

  Future<void> _updateLanguage(String? language) async {
    if (language == null) return;
    setState(() => _selectedLanguage = language);
    try {
      await _flutterTts.setLanguage(language);
    } catch (_) {}
  }

  @override
  void dispose() {
    // Stop active speech synthesis and dispose text controller to prevent leaks.
    unawaited(_flutterTts.stop().catchError((_) {}));
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.canvas,
      appBar: AppBar(
        backgroundColor: AppPalette.canvas,
        foregroundColor: AppPalette.ink,
        title: const Text(
          'TTS Studio',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        actions: [
          Center(child: _buildLiveStatePill()),
          const SizedBox(width: 14),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_statusMessage != null) ...[
              _buildErrorBanner(_statusMessage!),
              const SizedBox(height: 12),
            ],
            _buildPresetStrip(),
            const SizedBox(height: 14),
            _buildScriptStudioCard(),
            const SizedBox(height: 16),
            _buildVoiceTuningCard(),
          ],
        ),
      ),
    );
  }

  Widget _buildLiveStatePill() {
    final bool isSpeaking = _ttsState == TtsPlaybackState.playing;
    final bool isPaused = _ttsState == TtsPlaybackState.paused;

    final String label = isSpeaking
        ? 'SPEAKING'
        : (isPaused ? 'PAUSED' : 'READY');
    final Color dotColor = isSpeaking
        ? AppPalette.success
        : (isPaused ? AppPalette.warning : AppPalette.ttsAccent);
    final Color bgColor = isSpeaking
        ? AppPalette.successSoft
        : (isPaused ? AppPalette.warningSoft : AppPalette.ttsAccentSoft);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: dotColor.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: dotColor,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBanner(String message) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppPalette.errorSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppPalette.error.withValues(alpha: 0.3)),
      ),
      child: Text(
        message,
        style: const TextStyle(fontSize: 12.5, color: AppPalette.error),
      ),
    );
  }

  Widget _buildPresetStrip() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 2, bottom: 8),
          child: Text(
            'QUICK SCRIPTS',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              color: AppPalette.inkMuted,
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: _sampleScripts.map((preset) {
              final isSelected = _textController.text.trim() == preset['text'];
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Material(
                  color: isSelected ? AppPalette.ink : AppPalette.surface,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () {
                      final script = preset['text']!;
                      _textController.text = script;
                      setState(() {});
                      if (preset['label'] == 'Bahasa Melayu' &&
                          _availableLanguages.contains('ms-MY')) {
                        _updateLanguage('ms-MY');
                      }
                      _speak(script);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isSelected ? AppPalette.ink : AppPalette.border,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.auto_awesome_rounded,
                            size: 14,
                            color: isSelected
                                ? const Color(0xFF86EFAC)
                                : AppPalette.ttsAccent,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            preset['label']!,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color:
                                  isSelected ? Colors.white : AppPalette.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildScriptStudioCard() {
    final fullText = _textController.text;
    final hasValidHighlight = _ttsState == TtsPlaybackState.playing &&
        _highlightEnd > _highlightStart &&
        _highlightEnd <= fullText.length;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppPalette.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppPalette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text(
                'Narration Text',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppPalette.ink,
                ),
              ),
              const Spacer(),
              if (_currentWord.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppPalette.ttsAccentSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '"$_currentWord"',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppPalette.ttsAccent,
                    ),
                  ),
                )
              else if (_textController.text.isNotEmpty)
                TextButton(
                  onPressed: () {
                    _textController.clear();
                    setState(() {});
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: AppPalette.inkMuted,
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('Clear', style: TextStyle(fontSize: 12)),
                ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _textController,
            maxLines: 4,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(
              fontSize: 14.5,
              height: 1.45,
              color: AppPalette.ink,
            ),
            decoration: InputDecoration(
              hintText: 'Type study notes or tap a quick script above...',
              hintStyle: const TextStyle(color: AppPalette.inkMuted),
              filled: true,
              fillColor: AppPalette.canvas,
              contentPadding: const EdgeInsets.all(14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppPalette.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppPalette.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(
                  color: AppPalette.ttsAccent,
                  width: 1.6,
                ),
              ),
            ),
          ),
          if (hasValidHighlight) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppPalette.ttsAccentSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppPalette.ttsAccent.withValues(alpha: 0.25),
                ),
              ),
              child: RichText(
                text: TextSpan(
                  style: const TextStyle(
                    fontSize: 13.5,
                    height: 1.45,
                    color: AppPalette.ink,
                  ),
                  children: [
                    TextSpan(text: fullText.substring(0, _highlightStart)),
                    TextSpan(
                      text: fullText.substring(_highlightStart, _highlightEnd),
                      style: const TextStyle(
                        backgroundColor: AppPalette.ttsAccent,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    TextSpan(text: fullText.substring(_highlightEnd)),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: () => _speak(),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppPalette.ttsAccent,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.play_arrow_rounded, size: 22),
              label: const Text(
                'Speak',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: OutlinedButton.icon(
                    onPressed:
                        _ttsState == TtsPlaybackState.playing ? _pause : null,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppPalette.ink,
                      side: const BorderSide(color: AppPalette.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.pause_rounded, size: 19),
                    label: const Text(
                      'Pause',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: OutlinedButton.icon(
                    onPressed:
                        _ttsState != TtsPlaybackState.stopped ? _stop : null,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppPalette.error,
                      side: BorderSide(
                        color: _ttsState != TtsPlaybackState.stopped
                            ? AppPalette.error.withValues(alpha: 0.45)
                            : AppPalette.border,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.stop_rounded, size: 19),
                    label: const Text(
                      'Stop',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildVoiceTuningCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppPalette.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppPalette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Voice Tuning',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppPalette.ink,
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            key: ValueKey(_selectedLanguage),
            initialValue: _selectedLanguage,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: 'Language / Locale',
              prefixIcon: const Icon(
                Icons.language_rounded,
                color: AppPalette.ttsAccent,
              ),
              filled: true,
              fillColor: AppPalette.canvas,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppPalette.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppPalette.border),
              ),
            ),
            items: _availableLanguages
                .map(
                  (lang) => DropdownMenuItem<String>(
                    value: lang,
                    child: Text(lang, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: _updateLanguage,
          ),
          const SizedBox(height: 16),
          _buildSliderRow(
            icon: Icons.speed_rounded,
            label: 'Speech Rate',
            valueText: '${_speechRate.toStringAsFixed(2)}x',
            value: _speechRate,
            min: 0.1,
            max: 1.0,
            divisions: 9,
            accentColor: AppPalette.ttsAccent,
            onChanged: _updateSpeechRate,
          ),
          _buildSliderRow(
            icon: Icons.tune_rounded,
            label: 'Voice Pitch',
            valueText: _pitch.toStringAsFixed(2),
            value: _pitch,
            min: 0.5,
            max: 2.0,
            divisions: 15,
            accentColor: AppPalette.ink,
            onChanged: _updatePitch,
          ),
          _buildSliderRow(
            icon: Icons.volume_up_rounded,
            label: 'Volume',
            valueText: '${(_volume * 100).round()}%',
            value: _volume,
            min: 0.0,
            max: 1.0,
            divisions: 10,
            accentColor: AppPalette.quizAccent,
            onChanged: _updateVolume,
          ),
        ],
      ),
    );
  }

  Widget _buildSliderRow({
    required IconData icon,
    required String label,
    required String valueText,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required Color accentColor,
    required ValueChanged<double> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: accentColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                    color: AppPalette.ink,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppPalette.canvas,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppPalette.border),
                ),
                child: Text(
                  valueText,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    color: accentColor,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ],
          ),
          Slider(
            value: value,
            min: min,
            max: max,
            divisions: divisions,
            activeColor: accentColor,
            label: valueText,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
