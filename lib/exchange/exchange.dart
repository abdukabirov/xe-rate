import 'package:flutter/material.dart';

import 'exchange_body.dart';
import 'sidebar.dart';

class Exchange extends StatelessWidget {
  final VoidCallback toggleTheme;
  final (String, String, int)? requestedPair;

  const Exchange({super.key, required this.toggleTheme, this.requestedPair});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('XE Rate')),
      endDrawer: Sidebar(toggleTheme: toggleTheme),
      body: SafeArea(child: ExchangeBody(requestedPair: requestedPair)),
    );
  }
}
