import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/auth_state.dart';

class InterviewScreen extends StatefulWidget {
  const InterviewScreen({super.key});
  @override
  State<InterviewScreen> createState() => _InterviewScreenState();
}

class _InterviewScreenState extends State<InterviewScreen> {
  bool loading = true;
  String? error;
  String? sessionId;
  List<dynamic> questions = [];
  List<dynamic> codingTasks = [];
  int qIndex = 0;
  final answerCtrl = TextEditingController();
  final codeCtrl = TextEditingController();
  String? feedback;
  String? reportSummary;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    setState(() { loading = true; error = null; });
    try {
      final api = context.read<AuthState>().api;
      final res = await api.postJson('/interviews/start', {'level': 'JUNIOR'});
      setState(() {
        sessionId = res['session']['id'] as String;
        questions = (res['questions'] as List?) ?? [];
        codingTasks = (res['codingTasks'] as List?) ?? [];
        if (codingTasks.isNotEmpty) {
          codeCtrl.text = (codingTasks.first['starterCode'] ?? '').toString();
        }
      });
    } catch (e) {
      setState(() { error = e.toString(); });
    } finally {
      setState(() { loading = false; });
    }
  }

  Future<void> _submitAnswer() async {
    if (sessionId == null || qIndex >= questions.length) return;
    final q = questions[qIndex];
    try {
      final res = await context.read<AuthState>().api.postJson('/interviews/$sessionId/answer', {
        'questionId': q['id'],
        'answerText': answerCtrl.text.trim(),
      });
      setState(() {
        feedback = res['feedback']?['gaps']?.toString();
        answerCtrl.clear();
        if (qIndex < questions.length - 1) qIndex++;
      });
    } catch (e) {
      setState(() { error = e.toString(); });
    }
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
      setState(() { feedback = res['feedback']?['gaps']?.toString(); });
    } catch (e) {
      setState(() { error = e.toString(); });
    }
  }

  Future<void> _complete() async {
    if (sessionId == null) return;
    try {
      await context.read<AuthState>().api.postJson('/interviews/$sessionId/complete', {});
      final report = await context.read<AuthState>().api.getJson('/interviews/$sessionId/report');
      setState(() { reportSummary = 'Оценка: ${report['overallScore']}/100. Проблемных зон: ${(report['problemAreas'] as List?)?.length ?? 0}'; });
    } catch (e) {
      setState(() { error = e.toString(); });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final q = questions.isNotEmpty && qIndex < questions.length ? questions[qIndex] : null;
    final task = codingTasks.isNotEmpty ? codingTasks.first : null;
    return Scaffold(
      appBar: AppBar(title: const Text('Собеседование')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (error != null) Text(error!, style: const TextStyle(color: Colors.red)),
          if (q != null) ...[
            Text('Вопрос ${qIndex + 1}/${questions.length}', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(q['prompt']?.toString() ?? ''),
            const SizedBox(height: 8),
            TextField(controller: answerCtrl, maxLines: 5, decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'Ваш ответ')),
            const SizedBox(height: 8),
            FilledButton(onPressed: _submitAnswer, child: const Text('Отправить ответ')),
            const Divider(height: 32),
          ],
          if (task != null) ...[
            Text('Лайв-кодинг: ${task['title']}', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(task['description']?.toString() ?? ''),
            const SizedBox(height: 8),
            TextField(controller: codeCtrl, maxLines: 14, decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'Java код')),
            const SizedBox(height: 8),
            FilledButton.tonal(onPressed: _submitCode, child: const Text('Проверить код (LLM/тесты)')),
            const Divider(height: 32),
          ],
          if (feedback != null) Text('Feedback: $feedback'),
          const SizedBox(height: 12),
          FilledButton(onPressed: _complete, child: const Text('Завершить собес и получить отчёт')),
          if (reportSummary != null) ...[
            const SizedBox(height: 12),
            Card(child: Padding(padding: const EdgeInsets.all(16), child: Text(reportSummary!))),
          ],
        ],
      ),
    );
  }
}
