import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';

enum TtsPlaybackState { stopped, playing, paused }

/// SSW3401 Lab Task 3: Text-to-Speech (TTS) Studio.
///
/// Demonstrates:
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
          backgroundColor: Colors.red,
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
      appBar: AppBar(
        title: const Text('Text-to-Speech (TTS)'),
        backgroundColor: Colors.cyan.shade800,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildStatusBanner(),
            const SizedBox(height: 16),
            _buildScriptInputCard(),
            const SizedBox(height: 16),
            _buildAudioControlsCard(),
            const SizedBox(height: 16),
            _buildPresetAccessibilityCard(),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBanner() {
    final bool isSpeaking = _ttsState == TtsPlaybackState.playing;
    final bool isPaused = _ttsState == TtsPlaybackState.paused;

    final String stateLabel = isSpeaking
        ? 'SPEAKING'
        : (isPaused ? 'PAUSED' : 'READY');
    final Color stateColor = isSpeaking
        ? Colors.green.shade700
        : (isPaused ? Colors.orange.shade800 : Colors.cyan.shade800);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.cyan.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.cyan.shade200),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: stateColor.withValues(alpha: 0.15),
            child: Icon(
              isSpeaking ? Icons.graphic_eq : Icons.record_voice_over,
              color: stateColor,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: stateColor,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        stateLabel,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _currentWord.isNotEmpty
                            ? 'Word: "$_currentWord"'
                            : 'Accessible Speech Synthesizer',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: Colors.cyan.shade900,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  _statusMessage ??
                      'Adjust rate, pitch, volume, and language using flutter_tts.',
                  style: const TextStyle(fontSize: 12, color: Colors.black87),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScriptInputCard() {
    final fullText = _textController.text;
    final hasValidHighlight = _ttsState == TtsPlaybackState.playing &&
        _highlightEnd > _highlightStart &&
        _highlightEnd <= fullText.length;

    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Narration Text',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _textController,
              maxLines: 4,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: 'Type or choose a script below to read aloud...',
                border: OutlineInputBorder(),
              ),
            ),
            if (hasValidHighlight) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: RichText(
                  text: TextSpan(
                    style: const TextStyle(fontSize: 13, color: Colors.black87),
                    children: [
                      TextSpan(text: fullText.substring(0, _highlightStart)),
                      TextSpan(
                        text: fullText.substring(_highlightStart, _highlightEnd),
                        style: TextStyle(
                          backgroundColor: Colors.yellow.shade300,
                          fontWeight: FontWeight.bold,
                          color: Colors.black,
                        ),
                      ),
                      TextSpan(text: fullText.substring(_highlightEnd)),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  onPressed: () => _speak(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.cyan.shade800,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Speak'),
                ),
                OutlinedButton.icon(
                  onPressed:
                      _ttsState == TtsPlaybackState.playing ? _pause : null,
                  icon: const Icon(Icons.pause),
                  label: const Text('Pause'),
                ),
                OutlinedButton.icon(
                  onPressed:
                      _ttsState != TtsPlaybackState.stopped ? _stop : null,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red.shade700,
                  ),
                  icon: const Icon(Icons.stop),
                  label: const Text('Stop'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAudioControlsCard() {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Speech & Accessibility Controls',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey(_selectedLanguage),
              initialValue: _selectedLanguage,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Language / Locale',
                prefixIcon: Icon(Icons.language),
                border: OutlineInputBorder(),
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
            const SizedBox(height: 14),
            _buildSliderControl(
              icon: Icons.speed,
              label: 'Speech Rate',
              valueText: '${_speechRate.toStringAsFixed(2)}x',
              value: _speechRate,
              min: 0.1,
              max: 1.0,
              divisions: 9,
              color: Colors.cyan.shade800,
              onChanged: _updateSpeechRate,
            ),
            _buildSliderControl(
              icon: Icons.tune,
              label: 'Voice Pitch',
              valueText: _pitch.toStringAsFixed(2),
              value: _pitch,
              min: 0.5,
              max: 2.0,
              divisions: 15,
              color: Colors.indigo,
              onChanged: _updatePitch,
            ),
            _buildSliderControl(
              icon: Icons.volume_up,
              label: 'Volume',
              valueText: '${(_volume * 100).round()}%',
              value: _volume,
              min: 0.0,
              max: 1.0,
              divisions: 10,
              color: Colors.teal,
              onChanged: _updateVolume,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSliderControl({
    required IconData icon,
    required String label,
    required String valueText,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required Color color,
    required ValueChanged<double> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            Text(
              valueText,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: color,
                fontFamily: 'monospace',
              ),
            ),
          ],
        ),
        Slider(
          value: value,
          min: min,
          max: max,
          divisions: divisions,
          activeColor: color,
          label: valueText,
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _buildPresetAccessibilityCard() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Quick Accessible Narration Presets',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            const Text(
              'Tap a preset to load and speak it immediately:',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _sampleScripts.map((preset) {
                return ActionChip(
                  avatar: const Icon(Icons.campaign, size: 16),
                  label: Text(preset['label']!),
                  onPressed: () {
                    final script = preset['text']!;
                    _textController.text = script;
                    setState(() {});
                    if (preset['label'] == 'Bahasa Melayu' &&
                        _availableLanguages.contains('ms-MY')) {
                      _updateLanguage('ms-MY');
                    }
                    _speak(script);
                  },
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}
