import 'package:flutter/material.dart';

import '../theme/theme.dart';
import '/crypto/crypto.dart';
import '/currency/currency.dart';
import '/exchange/exchange.dart';

final routes = {
  '/Crypto': (context) => Crypto(toggleTheme: () {}, theme: darkTheme),
  '/Currency': (context) => Currency(toggleTheme: () {}, theme: darkTheme),
  '/Exchange': (context) => Exchange(toggleTheme: () {}),
};

class BottomBar extends StatefulWidget {
  const BottomBar({
    super.key,
    required this.toggleTheme,
    required this.currentTheme,
  });

  final VoidCallback toggleTheme;
  final ThemeData currentTheme;

  @override
  BottomBarState createState() => BottomBarState();
}

class BottomBarState extends State<BottomBar> {
  final PageController _pageController = PageController();
  int _currentIndex = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PageView(
        controller: _pageController,
        onPageChanged: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        children: [
          Crypto(toggleTheme: widget.toggleTheme, theme: widget.currentTheme),
          Currency(toggleTheme: widget.toggleTheme, theme: widget.currentTheme),
          Exchange(toggleTheme: widget.toggleTheme),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          if (MediaQuery.disableAnimationsOf(context)) {
            _pageController.jumpToPage(index);
            return;
          }
          _pageController.animateToPage(
            index,
            duration: const Duration(milliseconds: 250),
            curve: Curves.linear,
          );
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.currency_bitcoin_rounded),
            label: 'Crypto',
          ),
          NavigationDestination(
            icon: Icon(Icons.currency_pound_rounded),
            label: 'Currency',
          ),
          NavigationDestination(
            icon: Icon(Icons.currency_exchange),
            label: 'Exchange',
          ),
        ],
      ),
    );
  }
}
