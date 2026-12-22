import 'dart:convert';
import 'dart:math';
import '../tts_player_stub.dart' if (dart.library.html) '../tts_player_web.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../config.dart';
import '../state/auth_state.dart';

class RobotAvatar extends StatefulWidget {
  final bool speaking;
  final bool thinking;
  final double size;
  final String name;
  final bool female;
  const RobotAvatar({super.key, this.speaking = false, this.thinking = false, this.size = 140, this.name = 'Илья', this.female = false});

  @override
  State<RobotAvatar> createState() => _RobotAvatarState();
}

class _RobotAvatarState extends State<RobotAvatar> with TickerProviderStateMixin {
  late final AnimationController _blinkCtrl;
  late final AnimationController _talkCtrl;
  late final AnimationController _floatCtrl;
  late final AnimationController _nodCtrl;

  @override
  void initState() {
    super.initState();
    _blinkCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 160));
    _talkCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 180));
    _floatCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat(reverse: true);
    _nodCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat(reverse: true);
    _scheduleBlink();
    if (widget.speaking || widget.thinking) _talkCtrl.repeat(reverse: true);
  }

  void _scheduleBlink() async {
    while (mounted) {
      await Future.delayed(const Duration(milliseconds: 2400));
      if (!mounted) return;
      try {
        await _blinkCtrl.forward();
        await _blinkCtrl.reverse();
      } catch (_) {}
    }
  }

  @override
  void didUpdateWidget(covariant RobotAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final active = widget.speaking || widget.thinking;
    final wasActive = oldWidget.speaking || oldWidget.thinking;
    if (active && !wasActive) {
      _talkCtrl.repeat(reverse: true);
    } else if (!active && wasActive) {
      _talkCtrl.stop();
      _talkCtrl.value = 0;
    }
  }

  @override
  void dispose() {
    _blinkCtrl.dispose();
    _talkCtrl.dispose();
    _floatCtrl.dispose();
    _nodCtrl.dispose();
    super.dispose();
  }

  @override
    @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return AnimatedBuilder(
      animation: Listenable.merge([_blinkCtrl, _talkCtrl, _floatCtrl, _nodCtrl]),
      builder: (context, _) {
        final blink = 1 - (_blinkCtrl.value * 0.92);
        final talk = widget.speaking ? (0.2 + _talkCtrl.value * 0.8) : (widget.thinking ? 0.15 : 0.05);
        final floatY = (_floatCtrl.value - 0.5) * 5;
        final nod = (_nodCtrl.value - 0.5) * 0.03;
        return Transform.translate(
          offset: Offset(0, floatY),
          child: Transform.rotate(
            angle: nod,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: s,
                  height: s,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.18), blurRadius: 18, offset: const Offset(0, 8))],
                  ),
                  child: ClipOval(
                    child: widget.female
                        ? CustomPaint(
                            size: Size(s, s),
                            painter: _RobotFacePainter(speaking: widget.speaking, thinking: widget.thinking, t: talk * 10, female: true),
                          )
                        : Stack(
                            fit: StackFit.expand,
                            children: [
                              Image.asset('assets/avatars/ilya.webp', fit: BoxFit.cover),
                              if (widget.speaking || widget.thinking)
                                Container(color: Colors.black.withOpacity(widget.speaking ? 0.03 : 0.06)),
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 8)]),
                  child: Text(widget.speaking ? 'Говорю...' : (widget.thinking ? 'Думаю...' : '${widget.name} · AI-интервьюер'), style: TextStyle(fontSize: 12, color: Colors.blueGrey.shade700, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _RobotFacePainter extends CustomPainter {
  final bool speaking;
  final bool thinking;
  final double t;
  final bool female;
  _RobotFacePainter({required this.speaking, required this.thinking, required this.t, this.female = false});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2 + 8);

    canvas.drawOval(
      Rect.fromCenter(center: c.translate(0, 112), width: 190, height: 30),
      Paint()..color = const Color(0x22000000)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );

    // neck
    final neckRect = RRect.fromRectAndRadius(Rect.fromCenter(center: c.translate(0, 98), width: 74, height: 60), const Radius.circular(20));
    canvas.drawRRect(neckRect, Paint()..shader = const LinearGradient(colors: [Color(0xFFE6C7B0), Color(0xFFD2A88C)], begin: Alignment.topCenter, end: Alignment.bottomCenter).createShader(neckRect.outerRect));

    // head
    final headRect = RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: 188, height: 224), const Radius.circular(78));
    canvas.drawRRect(headRect, Paint()..shader = const RadialGradient(center: Alignment(-0.25, -0.35), radius: 1.2, colors: [Color(0xFFFBEFE7), Color(0xFFF0D6C2), Color(0xFFD9B093)]).createShader(headRect.outerRect));

    // jaw shadow
    final jawShadow = Path()..moveTo(c.dx - 82, c.dy + 30)..quadraticBezierTo(c.dx, c.dy + 118, c.dx + 82, c.dy + 30)..quadraticBezierTo(c.dx, c.dy + 96, c.dx - 82, c.dy + 30)..close();
    canvas.drawPath(jawShadow, Paint()..color = const Color(0x12000000));

    // hair
    final hairPath = Path()
      ..moveTo(c.dx - 100, c.dy + (female ? 52 : -6))
      ..quadraticBezierTo(c.dx - 96, c.dy - 118, c.dx, c.dy - 128)
      ..quadraticBezierTo(c.dx + 96, c.dy - 118, c.dx + 100, c.dy + (female ? 52 : -6))
      ..quadraticBezierTo(c.dx + 78, c.dy - 46, c.dx + (female ? 28 : 38), c.dy - 52)
      ..quadraticBezierTo(c.dx, c.dy - 64, c.dx - (female ? 28 : 38), c.dy - 52)
      ..quadraticBezierTo(c.dx - 78, c.dy - 46, c.dx - 100, c.dy + (female ? 52 : -6))
      ..close();
    canvas.drawPath(hairPath, Paint()..shader = LinearGradient(colors: female ? const [Color(0xFF6B442F), Color(0xFF3D261C)] : const [Color(0xFF4F3C33), Color(0xFF2E221D)], begin: Alignment.topLeft, end: Alignment.bottomRight).createShader(Rect.fromCenter(center: c.translate(0, -40), width: 220, height: 200)));

    // ears
    for (final dx in [-96.0, 96.0]) {
      canvas.drawOval(Rect.fromCenter(center: Offset(c.dx + dx, c.dy + 4), width: 20, height: 30), Paint()..color = const Color(0xFFE7CBBB));
    }

    // eyebrows
    final browPaint = Paint()..style = PaintingStyle.stroke..strokeWidth = female ? 3.0 : 3.8..strokeCap = StrokeCap.round..color = female ? const Color(0xFF6A4A3A) : const Color(0xFF4A372F);
    for (final dx in [-38.0, 38.0]) {
      final p = Path()..moveTo(c.dx + dx - 20, c.dy - 28)..quadraticBezierTo(c.dx + dx, c.dy - 36, c.dx + dx + 20, c.dy - 28);
      canvas.drawPath(p, browPaint);
    }

    // eyes
    final eyeY = c.dy - 6;
    final blinkH = thinking ? (sin(t * 2) > 0.95 ? 1.5 : 8.0) : 8.0;
    for (final dx in [-36.0, 36.0]) {
      final eyeCenter = Offset(c.dx + dx, eyeY);
      // eye white
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: eyeCenter, width: 28, height: blinkH + 6), const Radius.circular(14)), Paint()..color = const Color(0xFFFDFDFD));
      if (blinkH > 3) {
        canvas.drawCircle(eyeCenter.translate(0, 1), 5.5, Paint()..color = female ? const Color(0xFF6B4F43) : const Color(0xFF4A5D4F));
        canvas.drawCircle(eyeCenter.translate(0, 1), 3.0, Paint()..color = const Color(0xFF1F1F1F));
        canvas.drawCircle(eyeCenter.translate(1.8, -0.8), 1.4, Paint()..color = Colors.white);
      } else {
        canvas.drawLine(eyeCenter.translate(-10, 0), eyeCenter.translate(10, 0), Paint()..color = const Color(0xFF6A544A)..strokeWidth = 2);
      }
      // upper lid
      final lid = Path()..moveTo(eyeCenter.dx - 16, eyeCenter.dy)..quadraticBezierTo(eyeCenter.dx, eyeCenter.dy - 10, eyeCenter.dx + 16, eyeCenter.dy);
      canvas.drawPath(lid, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.6..color = const Color(0xFF8B6A5A));
    }

    // nose
    final nose = Path()
      ..moveTo(c.dx - 2, c.dy - 24)
      ..quadraticBezierTo(c.dx + 2, c.dy + 8, c.dx + 8, c.dy + 20)
      ..quadraticBezierTo(c.dx, c.dy + 24, c.dx - 8, c.dy + 20);
    canvas.drawPath(nose, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.2..color = const Color(0xFFB88F79)..strokeCap = StrokeCap.round);

    // lips / mouth
    final mouthY = c.dy + 58;
    if (speaking) {
      final double open = 5 + (sin(t * 10) + 1) * 6;
      final mouthRect = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(c.dx, mouthY), width: 46, height: open), const Radius.circular(14));
      canvas.drawRRect(mouthRect, Paint()..color = const Color(0xFF6D3F3A));
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(c.dx, mouthY + open * 0.15), width: 26, height: (open * 0.35).clamp(2, 8)), const Radius.circular(10)), Paint()..color = const Color(0xFFD46A6A));
    } else {
      final upper = Path()..moveTo(c.dx - 24, mouthY)..quadraticBezierTo(c.dx, mouthY - 4, c.dx + 24, mouthY);
      final lower = Path()..moveTo(c.dx - 24, mouthY)..quadraticBezierTo(c.dx, mouthY + (female ? 9 : 7), c.dx + 24, mouthY);
      canvas.drawPath(upper, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.2..color = const Color(0xFF9A5E57));
      canvas.drawPath(lower, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.2..color = const Color(0xFF9A5E57));
    }

    // subtle highlight
    canvas.drawOval(Rect.fromCenter(center: c.translate(-44, -56), width: 28, height: 52), Paint()..color = Colors.white.withOpacity(0.10));
  }

  @override
  bool shouldRepaint(covariant _RobotFacePainter oldDelegate) =>
      oldDelegate.speaking != speaking || oldDelegate.thinking != thinking || oldDelegate.t != t || oldDelegate.female != female;
}

class InterviewScreen extends StatefulWidget {
  const InterviewScreen({super.key});
  @override
  State<InterviewScreen> createState() => _InterviewScreenState();
}

class _InterviewScreenState extends State<InterviewScreen> {
  String selectedInterviewer = 'grigory'; // grigory | anna
  bool setupDone = false;
  String selectedTrack = 'JAVA';
  String selectedLevel = 'JUNIOR';
  bool loading = false;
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
  final TtsPlayer _audioPlayer = TtsPlayer();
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
      await _audioPlayer.stop();
      await _tts.stop();
      if (mounted) setState(() => _ttsSpeaking = false);
      return;
    }
    setState(() => _ttsSpeaking = true);
    try {
      final token = context.read<AuthState>().token;
      final uri = Uri.parse('${AppConfig.apiBaseUrl}/tts');
      final resp = await http.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'text': t, 'language': 'ru', 'speaker': selectedInterviewer}),
      ).timeout(const Duration(seconds: 180));
      if (resp.statusCode >= 200 && resp.statusCode < 300 && resp.bodyBytes.isNotEmpty) {
        _audioPlayer.onComplete(() { if (mounted) setState(() => _ttsSpeaking = false); });
        await _audioPlayer.playBytes(resp.bodyBytes);
        return;
      }
    } catch (_) {}
    try {
      await _tts.setLanguage('ru-RU');
      _tts.setCompletionHandler(() { if (mounted) setState(() => _ttsSpeaking = false); });
      await _tts.speak(t);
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

  String get _interviewerName => selectedInterviewer == 'anna' ? 'Анна' : 'Илья';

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

  Widget _buildSetup() {
    return Scaffold(
      appBar: AppBar(title: const Text('AI интервью')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<String>(
            value: selectedInterviewer,
            decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'AI интервьюер'),
            items: const [
              DropdownMenuItem(value: 'grigory', child: Text('Илья (мужской голос)')),
              DropdownMenuItem(value: 'anna', child: Text('Анна (женский голос)')),
            ],
            onChanged: (v) => setState(() => selectedInterviewer = v ?? 'grigory'),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: selectedTrack,
            decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'Направление'),
            items: const [
              DropdownMenuItem(value: 'JAVA', child: Text('Java разработчик')),
              DropdownMenuItem(value: 'ANALYTICS', child: Text('Системный аналитик')),
              DropdownMenuItem(value: 'QA', child: Text('Тестирование / QA')),
              DropdownMenuItem(value: 'ANDROID', child: Text('Android разработчик')),
              DropdownMenuItem(value: 'FRONTEND', child: Text('Frontend разработчик')),
              DropdownMenuItem(value: 'FULLSTACK', child: Text('Fullstack')),
              DropdownMenuItem(value: 'ALL', child: Text('Все направления')),
            ],
            onChanged: (v) => setState(() => selectedTrack = v ?? 'JAVA'),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: selectedLevel,
            decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'Уровень'),
            items: const [
              DropdownMenuItem(value: 'JUNIOR', child: Text('Junior')),
              DropdownMenuItem(value: 'MIDDLE', child: Text('Middle')),
              DropdownMenuItem(value: 'SENIOR', child: Text('Senior')),
            ],
            onChanged: (v) => setState(() => selectedLevel = v ?? 'JUNIOR'),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: loading ? null : () async { setState(() => setupDone = true); await _start(); },
            icon: const Icon(Icons.play_arrow),
            label: const Text('Начать интервью'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!setupDone) return _buildSetup();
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
          Row(
            children: [
              const Text('Интервьюер: ', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(width: 8),
              DropdownButton<String>(
                value: selectedInterviewer,
                items: const [
                  DropdownMenuItem(value: 'grigory', child: Text('Илья')),
                  DropdownMenuItem(value: 'anna', child: Text('Анна')),
                ],
                onChanged: (v) => setState(() => selectedInterviewer = v ?? 'grigory'),
              ),
            ],
          ),
          const SizedBox(height: 8),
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
