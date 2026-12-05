import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';
import 'app_shell.dart';
import 'login_screen.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const EventPlannerApp());
}

class EventPlannerApp extends StatelessWidget {
  const EventPlannerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Gather',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: const SessionGate(),
    );
  }
}

class SessionGate extends StatefulWidget {
  const SessionGate({super.key});

  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  late Future<Map<String, String>?> _sessionFuture;

  @override
  void initState() {
    super.initState();
    _sessionFuture = _loadSession();
  }

  Future<Map<String, String>?> _loadSession() async {
    final preferences = await SharedPreferences.getInstance();
    final token = preferences.getString('token');
    final email = preferences.getString('email');
    final role = preferences.getString('role');
    if (token == null || email == null || role == null) return null;
    return {'token': token, 'email': email, 'role': role};
  }

  Future<void> _signIn(String token, Map<String, dynamic> user) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString('token', token);
    await preferences.setString('email', user['email'] as String);
    await preferences.setString('role', user['role'] as String);
    if (!mounted) return;
    setState(() => _sessionFuture = _loadSession());
  }

  Future<void> _signOut() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove('token');
    await preferences.remove('email');
    await preferences.remove('role');
    if (!mounted) return;
    setState(() => _sessionFuture = Future.value(null));
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, String>?>(
      future: _sessionFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final session = snapshot.data;
        if (session == null) return LoginScreen(onSignedIn: _signIn);
        final api = ApiClient(token: session['token']!);
        return AppShell(
          api: api,
          email: session['email']!,
          role: session['role']!,
          onSignOut: _signOut,
        );
      },
    );
  }
}
