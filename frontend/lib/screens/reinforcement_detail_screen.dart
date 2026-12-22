import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../url_open_stub.dart' if (dart.library.html) '../url_open_web.dart';
import '../state/auth_state.dart';

class ReinforcementDetailScreen extends StatefulWidget {
  final String itemId;
  const ReinforcementDetailScreen({super.key, required this.itemId});

  @override
  State<ReinforcementDetailScreen> createState() => _ReinforcementDetailScreenState();
}

class _ReinforcementDetailScreenState extends State<ReinforcementDetailScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  bool loading = true;
  String? error;
  Map<String, dynamic>? item;
  List<dynamic> related = [];
  final Map<int, int?> selectedAnswers = {};
  final Map<int, bool> revealed = {};

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try {
      final api = context.read<AuthState>().api;
      final res = await api.getJson('/reinforcement/${widget.itemId}');
      setState(() {
        item = (res['item'] as Map?)?.cast<String, dynamic>();
        related = (res['related'] as List?) ?? [];
      });
    } catch (e) {
      setState(() { error = e.toString(); });
    } finally {
      setState(() { loading = false; });
    }
  }

  Map<String, dynamic>? _findByType(String type) {
    for (final r in related) {
      if (r is Map && r['type'] == type) return r.cast<String, dynamic>();
    }
    if (item != null && item!['type'] == type) return item;
    return null;
  }

  Map<String, dynamic> _parseContent(dynamic raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return raw.cast<String, dynamic>();
    if (raw is String && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) return decoded.cast<String, dynamic>();
      } catch (_) {}
    }
    return {};
  }

  Future<void> _completeItem(String id) async {
    try {
      await context.read<AuthState>().api.postJson('/reinforcement/$id/complete', {});
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Закрепление отмечено как выполненное')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Ошибка: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theoryItem = _findByType('EXPLANATION');
    final testItem = _findByType('TEST');
    final title = item?['title']?.toString() ?? 'Закрепление';
    final status = item?['status']?.toString() ?? 'PENDING';

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          if (status != 'COMPLETED' && item != null)
            TextButton.icon(
              onPressed: () => _completeItem(item!['id'].toString()),
              icon: const Icon(Icons.check),
              label: const Text('Готово'),
            ),
        ],
        bottom: TabBar(
          controller: _tabs,
          tabs: const [Tab(text: 'Теория'), Tab(text: 'Тест')],
        ),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? Center(child: Padding(padding: const EdgeInsets.all(16), child: Text(error!, style: const TextStyle(color: Colors.red))))
              : TabBarView(
                  controller: _tabs,
                  children: [
                    _buildTheory(theoryItem),
                    _buildTest(testItem),
                  ],
                ),
    );
  }

  Widget _buildTheory(Map<String, dynamic>? theory) {
    if (theory == null) {
      return const Center(child: Text('Теоретический материал недоступен'));
    }
    final content = _parseContent(theory['content']);
    final text = content['text']?.toString() ?? '';
    final keyPoints = (content['keyPoints'] as List?) ?? const [];
    final example = content['example']?.toString() ?? '';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Теория и объяснение', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        if (text.isNotEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(text),
            ),
          ),
        if (keyPoints.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('Ключевые моменты', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          ...keyPoints.map((p) => Card(
                child: ListTile(
                  leading: const Icon(Icons.lightbulb_outline),
                  title: Text(p.toString()),
                ),
              )),
        ],
        if (example.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('Пример / как отвечать', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(example),
            ),
          ),
        ],
        if (content['resources'] is Map) ...[
          const SizedBox(height: 12),
          Text('Материалы для изучения', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          ...(((content['resources'] as Map)['videos'] as List?) ?? const []).map((v) {
            final url = (v as Map)['url']?.toString() ?? '';
            return Card(child: ListTile(
              leading: const Icon(Icons.play_circle_outline),
              title: Text(v['title']?.toString() ?? 'Видео'),
              subtitle: Text(url, style: const TextStyle(color: Colors.blue, decoration: TextDecoration.underline)),
              onTap: url.isEmpty ? null : () => openUrl(url),
              trailing: IconButton(icon: const Icon(Icons.open_in_new), onPressed: url.isEmpty ? null : () => openUrl(url)),
            ));
          }),
          ...(((content['resources'] as Map)['articles'] as List?) ?? const []).map((a) {
            final url = (a as Map)['url']?.toString() ?? '';
            return Card(child: ListTile(
              leading: const Icon(Icons.article_outlined),
              title: Text(a['title']?.toString() ?? 'Статья'),
              subtitle: Text(url, style: const TextStyle(color: Colors.blue, decoration: TextDecoration.underline)),
              onTap: url.isEmpty ? null : () => openUrl(url),
              trailing: IconButton(icon: const Icon(Icons.open_in_new), onPressed: url.isEmpty ? null : () => openUrl(url)),
            ));
          }),
        ],
        const SizedBox(height: 16),
        if (theory['status'] != 'COMPLETED')
          FilledButton.icon(
            onPressed: () => _completeItem(theory['id'].toString()),
            icon: const Icon(Icons.check_circle_outline),
            label: const Text('Отметить теорию как пройденную'),
          ),
      ],
    );
  }

  Widget _buildTest(Map<String, dynamic>? test) {
    if (test == null) {
      return const Center(child: Text('Тест недоступен'));
    }
    final content = _parseContent(test['content']);
    final questions = (content['questions'] as List?) ?? [];

    // Backward compat: old format {"question":"..."}
    if (questions.isEmpty && content['question'] != null) {
      questions.add({
        'question': content['question'],
        'options': ['Знаю ответ', 'Частично знаю', 'Нужно повторить', 'Не знаю'],
        'correctIndex': 0,
        'explanation': 'Сверьтесь с теорией и сформулируйте полный ответ.',
      });
    }

    if (questions.isEmpty) {
      return const Center(child: Text('Вопросы теста не найдены'));
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Проверьте понимание', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        ...questions.asMap().entries.map((entry) {
          final idx = entry.key;
          final q = (entry.value as Map).cast<String, dynamic>();
          final opts = (q['options'] as List?) ?? const [];
          final correct = q['correctIndex'] is int ? q['correctIndex'] as int : int.tryParse('${q['correctIndex']}') ?? -1;
          final selected = selectedAnswers[idx];
          final isRevealed = revealed[idx] == true;
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Вопрос ${idx + 1}', style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 4),
                Text(q['question']?.toString() ?? '', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                ...opts.asMap().entries.map((o) {
                  final oi = o.key;
                  final selectedHere = selected == oi;
                  Color? tileColor;
                  if (isRevealed) {
                    if (oi == correct) tileColor = Colors.green.withOpacity(0.15);
                    else if (selectedHere) tileColor = Colors.red.withOpacity(0.12);
                  }
                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    decoration: BoxDecoration(color: tileColor, borderRadius: BorderRadius.circular(8)),
                    child: RadioListTile<int>(
                      value: oi,
                      groupValue: selected,
                      onChanged: isRevealed ? null : (v) => setState(() => selectedAnswers[idx] = v),
                      title: Text(o.value.toString()),
                      dense: true,
                    ),
                  );
                }),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.tonal(
                    onPressed: selected == null ? null : () => setState(() => revealed[idx] = true),
                    child: const Text('Проверить'),
                  ),
                ),
                if (isRevealed) ...[
                  const SizedBox(height: 8),
                  Text(
                    selected == correct ? 'Верно!' : 'Не совсем. Правильный ответ: ${correct >= 0 && correct < opts.length ? opts[correct] : ''}',
                    style: TextStyle(color: selected == correct ? Colors.green : Colors.orange, fontWeight: FontWeight.w600),
                  ),
                  if ((q['explanation']?.toString() ?? '').isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(q['explanation'].toString()),
                    ),
                ],
              ]),
            ),
          );
        }),
        const SizedBox(height: 8),
        if (test['status'] != 'COMPLETED')
          FilledButton.icon(
            onPressed: () => _completeItem(test['id'].toString()),
            icon: const Icon(Icons.check_circle_outline),
            label: const Text('Отметить тест как пройденный'),
          ),
      ],
    );
  }
}
