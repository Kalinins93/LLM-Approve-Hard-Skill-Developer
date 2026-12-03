import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../state/auth_state.dart';

class InterviewScreen extends StatefulWidget {
  const InterviewScreen({super.key});
  @override
  State<InterviewScreen> createState() => _InterviewScreenState();
}

class _InterviewScreenState extends State<InterviewScreen> {
  bool loading = true;
  bool submittingAnswer = false;
  String? error;
  String? sessionId;
  List<dynamic> questions = [];
  List<dynamic> codingTasks = [];
  int qIndex = 0;
  final answerCtrl = TextEditingController();
  final codeCtrl = TextEditingController();
  Map<String, dynamic>? lastFeedback;
  List<dynamic> followUpQuestions = [];
  final Map<int, TextEditingController> followUpCtrls = {};
  final Set<int> answeredFollowUps = {};
  bool followUpLoading = false;
  String? reportSummary;

  final SpeechToText _speech = SpeechToText();
  bool _speechReady = false;
  bool _isListening = false;
  String _listeningTarget = ''; // 'answer' or 'followup_<i>'
  final FlutterTts _tts = FlutterTts();
  bool _ttsSpeaking = false;
  bool _voiceAnswerMode = false;
  bool _listenQuestionMode = false;

  bool get _isSecureContext =>
      !kIsWeb || Uri.base.scheme == 'https' || Uri.base.host == 'localhost' || Uri.base.host == '127.0.0.1';

  @override
  void initState() {
    super.initState();
    _initVoice();
    _start();
  }

  Future<void> _initVoice() async {
    if (!_isSecureContext) {
      _speechReady = false;
    } else {
      try {
        _speechReady = await _speech.initialize(
          onStatus: (status) {
            if (!mounted) return;
            if (status == 'done' || status == 'notListening') {
              setState(() => _isListening = false);
            }
          },
          onError: (e) {
            if (!mounted) return;
            setState(() {
              _isListening = false;
              error = 'Ошибка голосового ввода: ${e.errorMsg}';
            });
          },
        );
      } catch (e) {
        _speechReady = false;
      }
    }
    try {
      await _tts.setLanguage('ru-RU');
      await _tts.setSpeechRate(0.45);
      _tts.setCompletionHandler(() {
        if (mounted) setState(() => _ttsSpeaking = false);
      });
      _tts.setCancelHandler(() {
        if (mounted) setState(() => _ttsSpeaking = false);
      });
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> _toggleListen(TextEditingController ctrl, String target) async {
    if (_isListening) {
      await _speech.stop();
      if (mounted) setState(() => _isListening = false);
      if (_listeningTarget == target) return;
    }
    if (!_isSecureContext) {
      if (mounted) {
        setState(() => error = 'Микрофон в браузере доступен только по HTTPS или на localhost. Откройте приложение по HTTPS.');
      }
      return;
    }
    if (!_speechReady) {
      try {
        _speechReady = await _speech.initialize(
          onStatus: (status) {
            if (!mounted) return;
            if (status == 'done' || status == 'notListening') {
              setState(() => _isListening = false);
            }
          },
          onError: (e) {
            if (!mounted) return;
            setState(() {
              _isListening = false;
              error = 'Ошибка голосового ввода: ${e.errorMsg}';
            });
          },
        );
      } catch (e) {
        _speechReady = false;
      }
    }
    if (!_speechReady) {
      if (mounted) setState(() => error = 'Микрофон недоступен. Разрешите доступ к микрофону в браузере и попробуйте снова.');
      return;
    }

    String? localeId;
    try {
      final locales = await _speech.locales();
      final ru = locales.where((l) => l.localeId.toLowerCase().startsWith('ru'));
      if (ru.isNotEmpty) {
        localeId = ru.first.localeId;
      } else {
        final sys = await _speech.systemLocale();
        localeId = sys?.localeId;
      }
    } catch (_) {}

    setState(() {
      _isListening = true;
      _listeningTarget = target;
      error = null;
    });
    try {
      await _speech.listen(
        localeId: localeId,
        listenMode: ListenMode.dictation,
        partialResults: true,
        onResult: (result) {
          if (!mounted) return;
          final text = result.recognizedWords.trim();
          if (text.isEmpty) return;
          setState(() {
            ctrl.text = text;
            ctrl.selection = TextSelection.fromPosition(TextPosition(offset: ctrl.text.length));
          });
        },
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _isListening = false;
          error = 'Не удалось запустить голосовой ввод: ';
        });
      }
    }
  }

  Future<void> _speak(String text) async {
    final t = text.trim();
    if (t.isEmpty) return;
    if (_ttsSpeaking) {
      await _tts.stop();
      if (mounted) setState(() => _ttsSpeaking = false);
      return;
    }
    setState(() => _ttsSpeaking = true);
    try {
      await _tts.setLanguage('ru-RU');
      final res = await _tts.speak(t);
      if (res == 0 && mounted) {
        setState(() {
          _ttsSpeaking = false;
          error = 'Озвучка недоступна в этом браузере';
        });
      }
    } catch (e) {
      if (mounted) setState(() { _ttsSpeaking = false; error = 'Ошибка озвучки: $e'; });
    }
  }

  void _resetFollowUps() {
    for (final c in followUpCtrls.values) {
      c.dispose();
    }
    followUpCtrls.clear();
    answeredFollowUps.clear();
    followUpQuestions = [];
  }

  Future<void> _start() async {
    setState(() {
      loading = true;
      error = null;
      reportSummary = null;
      lastFeedback = null;
      _resetFollowUps();
    });
    try {
      final api = context.read<AuthState>().api;
      final res = await api.postJson('/interviews/start', {'level': 'JUNIOR'});
      setState(() {
        sessionId = res['session']['id'] as String;
        questions = (res['questions'] as List?) ?? [];
        codingTasks = (res['codingTasks'] as List?) ?? [];
        qIndex = 0;
        if (codingTasks.isNotEmpty) {
          codeCtrl.text = (codingTasks.first['starterCode'] ?? '').toString();
        }
      });
      _speakCurrentQuestionIfNeeded();
    } catch (e) {
      setState(() {
        error = e.toString();
      });
    } finally {
      setState(() {
        loading = false;
      });
    }
  }

  Future<void> _submitAnswer() async {
    if (sessionId == null || qIndex >= questions.length || submittingAnswer) return;
    final text = answerCtrl.text.trim();
    if (text.isEmpty) return;
    final q = questions[qIndex];
    setState(() {
      submittingAnswer = true;
      error = null;
    });
    try {
      final res = await context.read<AuthState>().api.postJson('/interviews/$sessionId/answer', {
        'questionId': q['id'],
        'answerText': text,
      });
      final fb = Map<String, dynamic>.from((res['feedback'] as Map?) ?? {});
      final fqs = (fb['followUpQuestions'] as List?) ?? [];
      setState(() {
        lastFeedback = fb;
        _resetFollowUps();
        followUpQuestions = fqs;
        for (var i = 0; i < followUpQuestions.length; i++) {
          followUpCtrls[i] = TextEditingController();
        }
        answerCtrl.clear();
      });
    } catch (e) {
      setState(() {
        error = e.toString();
      });
    } finally {
      setState(() {
        submittingAnswer = false;
      });
    }
  }

  Future<void> _submitFollowUp(int index) async {
    if (sessionId == null || qIndex >= questions.length || followUpLoading) return;
    if (index < 0 || index >= followUpQuestions.length) return;
    final ctrl = followUpCtrls[index];
    final text = ctrl?.text.trim() ?? '';
    if (text.isEmpty) return;
    final q = questions[qIndex];
    final fq = followUpQuestions[index].toString();
    setState(() {
      followUpLoading = true;
      error = null;
    });
    try {
      final res = await context.read<AuthState>().api.postJson('/interviews/$sessionId/follow-up', {
        'questionId': q['id'],
        'followUpQuestion': fq,
        'answerText': text,
      });
      final fb = Map<String, dynamic>.from((res['feedback'] as Map?) ?? {});
      final newFqs = (fb['followUpQuestions'] as List?) ?? [];
      setState(() {
        answeredFollowUps.add(index);
        lastFeedback = fb;
        // Append new follow-up questions from agent, avoiding duplicates, cap total.
        for (final item in newFqs) {
          final s = item.toString().trim();
          if (s.isEmpty) continue;
          final exists = followUpQuestions.any((e) => e.toString().trim() == s);
          if (!exists && followUpQuestions.length < 5) {
            final newIndex = followUpQuestions.length;
            followUpQuestions = [...followUpQuestions, s];
            followUpCtrls[newIndex] = TextEditingController();
          }
        }
      });
    } catch (e) {
      setState(() {
        error = e.toString();
      });
    } finally {
      setState(() {
        followUpLoading = false;
      });
    }
  }

  void _speakCurrentQuestionIfNeeded() {
    if (!_listenQuestionMode) return;
    if (questions.isNotEmpty && qIndex < questions.length) {
      _speak(questions[qIndex]['prompt']?.toString() ?? '');
    }
  }

  void _nextQuestion() {
    setState(() {
      if (qIndex < questions.length - 1) {
        qIndex++;
      }
      lastFeedback = null;
      _resetFollowUps();
      answerCtrl.clear();
    });
    _speakCurrentQuestionIfNeeded();
  }

  Future<void> _submitCode() async {
    if (sessionId == null || codingTasks.isEmpty) return;
    final task = codingTasks.first;
    try {
      final res = await context.read<AuthState>().api.postJson('/interviews/$sessionId/code', {
        'taskId': task['id'],
        'code': codeCtrl.text,
        'language': 'java',
      });
      setState(() {
        lastFeedback = Map<String, dynamic>.from((res['feedback'] as Map?) ?? {});
      });
    } catch (e) {
      setState(() {
        error = e.toString();
      });
    }
  }

  Future<void> _complete() async {
    if (sessionId == null) return;
    try {
      await context.read<AuthState>().api.postJson('/interviews/$sessionId/complete', {});
      final report = await context.read<AuthState>().api.getJson('/interviews/$sessionId/report');
      setState(() {
        reportSummary = 'Счёт: ${report['overallScore']}/100. Проблемных зон: ${(report['problemAreas'] as List?)?.length ?? 0}';
      });
    } catch (e) {
      setState(() {
        error = e.toString();
      });
    }
  }

  Widget _buildFeedbackCard() {
    final fb = lastFeedback;
    if (fb == null) return const SizedBox.shrink();
    final strengths = (fb['strengths'] as List?) ?? [];
    final gaps = (fb['gaps'] as List?) ?? [];
    final verdict = fb['verdict']?.toString();
    final score = fb['score']?.toString();
    final ideal = fb['idealAnswer']?.toString() ?? '';
    final needsFollowUp = fb['needsFollowUp'] == true;
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Оценка агента', style: Theme.of(context).textTheme.titleMedium),
            if (score != null) Text('Балл: $score/5${verdict != null ? ' · $verdict' : ''}'),
            if (strengths.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('Сильно: ${strengths.join('; ')}'),
            ],
            if (gaps.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text('Пробелы: ${gaps.join('; ')}'),
            ],
            if (ideal.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('Эталонный ответ:', style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 4),
              Text(ideal),
            ],
            const SizedBox(height: 8),
            Text(
              needsFollowUp || followUpQuestions.isNotEmpty
                  ? 'Агент добавил уточняющие вопросы по вашему ответу.'
                  : 'Ответ принят. Можно переходить дальше.',
              style: TextStyle(color: needsFollowUp ? Colors.orange[800] : Colors.green[800]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFollowUps() {
    if (followUpQuestions.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Text('Уточняющие вопросы от агента', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        ...List.generate(followUpQuestions.length, (i) {
          final fq = followUpQuestions[i].toString();
          final ctrl = followUpCtrls[i];
          final answered = answeredFollowUps.contains(i);
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: Text('Follow-up ${i + 1}: $fq')),
                      IconButton(
                        tooltip: 'Озвучить вопрос',
                        onPressed: () => _speak(fq),
                        icon: const Icon(Icons.volume_up),
                        iconSize: 20,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: ctrl,
                    maxLines: 3,
                    enabled: !answered,
                    decoration: InputDecoration(
                      border: const OutlineInputBorder(),
                      labelText: answered ? 'Ответ отправлен' : 'Ваш ответ на уточнение',
                      suffixIcon: IconButton(
                        tooltip: _isListening && _listeningTarget == 'followup_$i' ? 'Остановить запись' : 'Голосовой ввод',
                        onPressed: answered || ctrl == null ? null : () => _toggleListen(ctrl, 'followup_$i'),
                        icon: Icon(_isListening && _listeningTarget == 'followup_$i' ? Icons.mic : Icons.mic_none),
                        color: _isListening && _listeningTarget == 'followup_$i' ? Colors.red : null,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  FilledButton.tonal(
                    onPressed: answered || followUpLoading ? null : () => _submitFollowUp(i),
                    child: Text(answered ? 'Отвечено' : 'Ответить на уточнение'),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final q = questions.isNotEmpty && qIndex < questions.length ? questions[qIndex] : null;
    final task = codingTasks.isNotEmpty ? codingTasks.first : null;
    final hasPendingFollowUps = followUpQuestions.any((_) => true) &&
        answeredFollowUps.length < followUpQuestions.length;

    return Scaffold(
      appBar: AppBar(title: const Text('Собеседование')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(error!, style: const TextStyle(color: Colors.red)),
            ),
          if (q != null) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text('Вопрос:', style: TextStyle(fontWeight: FontWeight.w600)),
                ChoiceChip(
                  label: const Text('Читать'),
                  selected: !_listenQuestionMode,
                  onSelected: (_) { setState(() => _listenQuestionMode = false); _tts.stop(); },
                ),
                ChoiceChip(
                  label: const Text('Слушать'),
                  selected: _listenQuestionMode,
                  onSelected: (_) { setState(() => _listenQuestionMode = true); _speakCurrentQuestionIfNeeded(); },
                ),
                const SizedBox(width: 12),
                const Text('Ответ:', style: TextStyle(fontWeight: FontWeight.w600)),
                ChoiceChip(
                  label: const Text('Писать'),
                  selected: !_voiceAnswerMode,
                  onSelected: (_) => setState(() => _voiceAnswerMode = false),
                ),
                ChoiceChip(
                  label: const Text('Голосом'),
                  selected: _voiceAnswerMode,
                  onSelected: (_) => setState(() => _voiceAnswerMode = true),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text('Вопрос ${qIndex + 1}/${questions.length}', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Text(q['prompt']?.toString() ?? '')),
                IconButton(
                  tooltip: _ttsSpeaking ? 'Остановить озвучку' : 'Озвучить вопрос',
                  onPressed: () => _speak(q['prompt']?.toString() ?? ''),
                  icon: Icon(_ttsSpeaking ? Icons.stop_circle_outlined : Icons.volume_up),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: answerCtrl,
              maxLines: 5,
              decoration: InputDecoration(
                border: const OutlineInputBorder(),
                labelText: 'Ваш ответ',
                suffixIcon: IconButton(
                  tooltip: _isListening && _listeningTarget == 'answer' ? 'Остановить запись' : 'Голосовой ввод',
                  onPressed: () => _toggleListen(answerCtrl, 'answer'),
                  icon: Icon(_isListening && _listeningTarget == 'answer' ? Icons.mic : Icons.mic_none),
                  color: _isListening && _listeningTarget == 'answer' ? Colors.red : null,
                ),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: submittingAnswer ? null : _submitAnswer,
              child: Text(submittingAnswer ? 'Агент проверяет...' : 'Отправить ответ'),
            ),
            _buildFeedbackCard(),
            _buildFollowUps(),
            const SizedBox(height: 8),
            Row(
              children: [
                if (qIndex < questions.length - 1)
                  FilledButton.tonal(
                    onPressed: hasPendingFollowUps ? null : _nextQuestion,
                    child: const Text('Следующий вопрос'),
                  ),
                if (hasPendingFollowUps)
                  const Padding(
                    padding: EdgeInsets.only(left: 12),
                    child: Expanded(child: Text('Ответьте на уточняющие вопросы, затем переходите дальше.')),
                  ),
              ],
            ),
            const Divider(height: 32),
          ],
          if (task != null) ...[
            Text('Лайв-кодинг: ${task['title']}', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(task['description']?.toString() ?? ''),
            const SizedBox(height: 8),
            TextField(
              controller: codeCtrl,
              maxLines: 14,
              decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'Java код'),
            ),
            const SizedBox(height: 8),
            FilledButton.tonal(onPressed: _submitCode, child: const Text('Проверить код (LLM/тесты)')),
            const Divider(height: 32),
          ],
          const SizedBox(height: 12),
          FilledButton(onPressed: _complete, child: const Text('Завершить сессию и получить отчёт')),
          if (reportSummary != null) ...[
            const SizedBox(height: 12),
            Card(child: Padding(padding: const EdgeInsets.all(16), child: Text(reportSummary!))),
          ],
        ],
      ),
    );
  }
}
