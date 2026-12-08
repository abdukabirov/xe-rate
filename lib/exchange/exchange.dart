import 'package:flutter/material.dart';

import 'exchange_body.dart';
import 'sidebar.dart';

class Exchange extends StatelessWidget {
  final VoidCallback toggleTheme;

  const Exchange({super.key, required this.toggleTheme});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(centerTitle: true, title: const Text('XE')),
      endDrawer: Sidebar(toggleTheme: toggleTheme),
      body: const SafeArea(child: ExchangeBody()),
    );
  }
}
