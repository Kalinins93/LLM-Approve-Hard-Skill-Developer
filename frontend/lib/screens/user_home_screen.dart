import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/auth_state.dart';
import 'interview_screen.dart';
import 'reinforcement_detail_screen.dart';

class UserHomeScreen extends StatefulWidget {
  const UserHomeScreen({super.key});
  @override
  State<UserHomeScreen> createState() => _UserHomeScreenState();
}

class _UserHomeScreenState extends State<UserHomeScreen> {
  Map<String, dynamic>? stats;
  List<dynamic> reinforcement = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try {
      final api = context.read<AuthState>().api;
      final s = await api.getJson('/stats'); // private, owner-only
      final r = await api.getList('/reinforcement'); // private, owner-only
      setState(() { stats = s; reinforcement = r; });
    } catch (e) {
      setState(() { error = e.toString(); });
    } finally {
      setState(() { loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    final summary = (stats?['summary'] as Map?) ?? {};
    final topics = (stats?['stats'] as List?) ?? [];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Моя подготовка'),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
          IconButton(onPressed: auth.logout, icon: const Icon(Icons.logout)),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const InterviewScreen()));
          _load();
        },
        label: const Text('Начать собес'),
        icon: const Icon(Icons.play_arrow),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? Center(child: Text(error!, style: const TextStyle(color: Colors.red)))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text('Приватная статистика', style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 8),
                    Wrap(spacing: 12, runSpacing: 12, children: [
                      _StatCard('Тем отслеживается', '${summary['trackedTopics'] ?? 0}'),
                      _StatCard('Средний балл', '${summary['averageScore'] ?? '-'}'),
                      _StatCard('Проблемных зон', '${summary['problemCount'] ?? 0}'),
                      _StatCard('Закрепление ждёт', '${summary['reinforcementPending'] ?? 0}'),
                    ]),
                    const SizedBox(height: 24),
                    Text('Знания по темам', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    ...topics.map((t) => ListTile(
                          title: Text((t['topic']?['name'] ?? 'Topic').toString()),
                          subtitle: Text('Попыток: ${t['attempts']} | Верных: ${t['correct']}'),
                          trailing: Text('${t['level']}%'),
                        )),
                    const Divider(height: 32),
                    Text('План закрепления', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    ...reinforcement.map((r) => Card(
                          child: ListTile(
                            onTap: () async {
                              await Navigator.of(context).push(MaterialPageRoute(
                                builder: (_) => ReinforcementDetailScreen(itemId: r['id'].toString()),
                              ));
                              _load();
                            },
                            title: Text(r['title']?.toString() ?? ''),
                            subtitle: Text('${r['type']} • ${r['status']}'),
                            trailing: r['status'] == 'PENDING'
                                ? TextButton(
                                    child: const Text('Готово'),
                                    onPressed: () async {
                                      await context.read<AuthState>().api.postJson('/reinforcement/${r['id']}/complete', {});
                                      _load();
                                    },
                                  )
                                : const Icon(Icons.check, color: Colors.green),
                          ),
                        )),
                    const SizedBox(height: 80),
                  ],
                ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  const _StatCard(this.label, this.value);
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 180,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 4),
            Text(label),
          ]),
        ),
      ),
    );
  }
}
