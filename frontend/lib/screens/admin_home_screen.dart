import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/auth_state.dart';

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});
  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  List<dynamic> users = [];
  List<dynamic> topics = [];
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
      // Admin sees account metadata only; no learning stats/endpoints.
      final u = await api.getList('/admin/users');
      final t = await api.getList('/admin/topics');
      setState(() { users = u; topics = t; });
    } catch (e) {
      setState(() { error = e.toString(); });
    } finally {
      setState(() { loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Админ-панель'),
          actions: [
            IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
            IconButton(onPressed: auth.logout, icon: const Icon(Icons.logout)),
          ],
          bottom: const TabBar(tabs: [Tab(text: 'Пользователи'), Tab(text: 'Темы')]),
        ),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : error != null
                ? Center(child: Text(error!, style: const TextStyle(color: Colors.red)))
                : TabBarView(children: [
                    ListView(
                      children: users.map((u) => ListTile(
                        title: Text(u['email']?.toString() ?? ''),
                        subtitle: Text('Роль: ${u['role']} • Статус: ${u['status']}'),
                        // Intentionally no stats, scores, problem areas.
                        trailing: u['role'] == 'USER'
                            ? TextButton(
                                child: Text(u['status'] == 'ACTIVE' ? 'Отключить' : 'Активировать'),
                                onPressed: () async {
                                  final next = u['status'] == 'ACTIVE' ? 'DISABLED' : 'ACTIVE';
                                  await context.read<AuthState>().api.patchJson('/admin/users/${u['id']}/status', {'status': next});
                                  _load();
                                },
                              )
                            : null,
                      )).toList(),
                    ),
                    ListView(
                      children: topics.map((t) => ListTile(
                        title: Text(t['name']?.toString() ?? ''),
                        subtitle: Text(t['description']?.toString() ?? ''),
                      )).toList(),
                    ),
                  ]),
      ),
    );
  }
}
