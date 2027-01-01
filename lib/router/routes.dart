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

class BottomBarState extends State<BottomBar>
    with SingleTickerProviderStateMixin {
  late final _sectionTransition = AnimationController(
    vsync: this,
    value: 1,
    duration: const Duration(milliseconds: 170),
  );
  late final _sectionOpacity = _sectionTransition
      .drive(CurveTween(curve: Curves.easeOutCubic))
      .drive(Tween(begin: 0.65, end: 1.0));
  final _navigators = List.generate(3, (_) => GlobalKey<NavigatorState>());
  final _visited = {0};
  int _currentIndex = 0;
  int _pairRequest = 0;
  final _requestedPair = ValueNotifier<(String, String, int)?>(null);

  @override
  void dispose() {
    _sectionTransition.dispose();
    _requestedPair.dispose();
    super.dispose();
  }

  void _select(int index) {
    if (index == _currentIndex) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _visited.add(index);
      _currentIndex = index;
    });
    if (MediaQuery.disableAnimationsOf(context)) {
      _sectionTransition.value = 1;
    } else {
      _sectionTransition.forward(from: 0);
    }
  }

  Widget _section(int index, WidgetBuilder root) {
    if (!_visited.contains(index)) return const SizedBox.shrink();
    return NavigatorPopHandler<Object?>(
      enabled: index == _currentIndex,
      onPopWithResult: (result) {
        final navigator = _navigators[index].currentState;
        if (index == _currentIndex && navigator != null && navigator.canPop()) {
          navigator.pop(result);
        }
      },
      child: TickerMode(
        enabled: index == _currentIndex,
        child: Navigator(
          key: _navigators[index],
          onGenerateRoute: (_) => MaterialPageRoute<void>(builder: root),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FadeTransition(
        opacity: _sectionOpacity,
        alwaysIncludeSemantics: true,
        child: IndexedStack(
          index: _currentIndex,
          children: [
            _section(
              0,
              (_) => Crypto(
                toggleTheme: widget.toggleTheme,
                theme: widget.currentTheme,
              ),
            ),
            _section(
              1,
              (_) => Currency(
                toggleTheme: widget.toggleTheme,
                theme: widget.currentTheme,
                onConvert: (base, quote) {
                  _requestedPair.value = (base, quote, ++_pairRequest);
                  _select(2);
                },
              ),
            ),
            _section(
              2,
              (_) => ValueListenableBuilder(
                valueListenable: _requestedPair,
                builder: (_, pair, _) => Exchange(
                  toggleTheme: widget.toggleTheme,
                  requestedPair: pair,
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        animationDuration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 200),
        selectedIndex: _currentIndex,
        onDestinationSelected: _select,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.show_chart_rounded),
            selectedIcon: Icon(Icons.currency_bitcoin_rounded),
            label: 'Markets',
          ),
          NavigationDestination(
            icon: Icon(Icons.public_outlined),
            selectedIcon: Icon(Icons.public),
            label: 'Rates',
          ),
          NavigationDestination(
            icon: Icon(Icons.swap_horiz_rounded),
            selectedIcon: Icon(Icons.currency_exchange),
            label: 'Convert',
          ),
        ],
      ),
    );
  }
}
