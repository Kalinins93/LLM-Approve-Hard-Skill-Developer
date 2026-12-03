import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'api/api_client.dart';
import 'state/auth_state.dart';
import 'screens/login_screen.dart';
import 'screens/user_home_screen.dart';
import 'screens/admin_home_screen.dart';

void main() {
  final api = ApiClient();
  runApp(ChangeNotifierProvider(create: (_) => AuthState(api)..restoreSession(), child: const App()));
}

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    if (auth.restoring) {
      return const MaterialApp(
        home: Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
      );
    }
    return MaterialApp(
      title: 'Java Interview Prep',
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: !auth.isLoggedIn
          ? const LoginScreen()
          : auth.user!.isAdmin
              ? const AdminHomeScreen()
              : const UserHomeScreen(),
    );
  }
}
