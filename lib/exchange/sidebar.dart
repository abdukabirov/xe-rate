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
          ListTile(
            title: Text('Dark Mode', style: theme.textTheme.bodyLarge),
            trailing: IconButton(
              icon: Icon(
                theme.brightness == Brightness.dark
                    ? Icons.dark_mode
                    : Icons.light_mode,
              ),
              onPressed: toggleTheme,
            ),
          ),
        ],
      ),
    );
  }
}
