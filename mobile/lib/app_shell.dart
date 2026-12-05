import 'package:flutter/material.dart';

import 'api_client.dart';
import 'booking_screens.dart';
import 'home_screen.dart';
import 'manager_screen.dart';
import 'theme.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.api, required this.email, required this.role, required this.onSignOut});
  final ApiClient api;
  final String email;
  final String role;
  final Future<void> Function() onSignOut;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final isManager = widget.role == 'manager';
    final pages = isManager
        ? [ManagerScreen(api: widget.api), ProfileScreen(email: widget.email, role: widget.role, onSignOut: widget.onSignOut)]
        : [HomeScreen(api: widget.api), CustomerBookingsScreen(api: widget.api), ProfileScreen(email: widget.email, role: widget.role, onSignOut: widget.onSignOut)];
    final destinations = isManager
        ? const [
            NavigationDestination(icon: Icon(Icons.inbox_outlined), selectedIcon: Icon(Icons.inbox), label: 'Requests'),
            NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
          ]
        : const [
            NavigationDestination(icon: Icon(Icons.explore_outlined), selectedIcon: Icon(Icons.explore), label: 'Explore'),
            NavigationDestination(icon: Icon(Icons.event_note_outlined), selectedIcon: Icon(Icons.event_note), label: 'Bookings'),
            NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
          ];
    return Scaffold(
      body: SafeArea(child: IndexedStack(index: _index, children: pages)),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (index) => setState(() => _index = index),
        destinations: destinations,
        indicatorColor: plum.withValues(alpha: .12),
      ),
    );
  }
}

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.email, required this.role, required this.onSignOut});
  final String email;
  final String role;
  final Future<void> Function() onSignOut;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          CircleAvatar(radius: 34, backgroundColor: plum.withValues(alpha: .12), child: const Icon(Icons.person, size: 34, color: plum)),
          const SizedBox(height: 14),
          Center(child: Text(email, style: Theme.of(context).textTheme.titleMedium)),
          const SizedBox(height: 5),
          Center(child: Text(role == 'manager' ? 'Event manager' : 'Customer')),
          const SizedBox(height: 26),
          Card(child: ListTile(leading: const Icon(Icons.verified_user_outlined), title: const Text('Signed in with email and password'), subtitle: Text('Account type: $role'))),
          const SizedBox(height: 14),
          OutlinedButton.icon(onPressed: onSignOut, icon: const Icon(Icons.logout), label: const Text('Sign out')),
        ],
      ),
    );
  }
}
