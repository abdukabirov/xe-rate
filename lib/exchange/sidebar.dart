import 'package:flutter/material.dart';

class Sidebar extends StatelessWidget {
  final VoidCallback toggleTheme;

  const Sidebar({super.key, required this.toggleTheme});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Drawer(
      backgroundColor: theme.scaffoldBackgroundColor,
      child: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text('Settings', style: theme.textTheme.titleLarge),
          ),
          SwitchListTile(
            title: Text('Dark Mode', style: theme.textTheme.bodyLarge),
            secondary: const Icon(Icons.dark_mode_outlined),
            value: theme.brightness == Brightness.dark,
            onChanged: (_) => toggleTheme(),
          ),
        ],
      ),
    );
  }
}
