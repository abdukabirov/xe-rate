import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'router/routes.dart';
import 'theme/theme.dart';

class XchangeApp extends StatefulWidget {
  const XchangeApp({super.key});

  @override
  XchangeAppState createState() => XchangeAppState();
}

class XchangeAppState extends State<XchangeApp> {
  bool _isDarkMode = false;
  bool _themeChanged = false;

  @override
  void initState() {
    super.initState();
    _loadTheme();
  }

  Future<void> _loadTheme() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      if (!mounted || _themeChanged) return;
      setState(() => _isDarkMode = preferences.getBool('isDarkMode') ?? false);
    } catch (_) {
      // The default theme remains available when storage is inaccessible.
    }
  }

  Future<void> _toggleTheme() async {
    _themeChanged = true;
    setState(() => _isDarkMode = !_isDarkMode);
    final isDarkMode = _isDarkMode;
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool('isDarkMode', isDarkMode);
    } catch (_) {
      // The selected theme still applies for the current session.
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: BottomBar(
        toggleTheme: _toggleTheme,
        currentTheme: _isDarkMode ? darkTheme : lightTheme,
      ),
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: _isDarkMode ? ThemeMode.dark : ThemeMode.light,
    );
  }
}
