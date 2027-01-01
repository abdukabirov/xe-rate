import 'package:flutter/cupertino.dart';

class RefreshSliver extends StatefulWidget {
  const RefreshSliver({super.key, required this.onRefresh});

  final Future<void> Function() onRefresh;

  @override
  State<RefreshSliver> createState() => _RefreshSliverState();
}

class _RefreshSliverState extends State<RefreshSliver> {
  Future<void>? _pending;

  Future<void> _refresh() {
    return _pending ??= Future<void>.sync(widget.onRefresh).whenComplete(() {
      _pending = null;
    });
  }

  @override
  Widget build(BuildContext context) =>
      CupertinoSliverRefreshControl(onRefresh: _refresh);
}

/// Shared viewport for screens that use the Markets refresh interaction.
class RefreshScrollView extends StatelessWidget {
  const RefreshScrollView({
    super.key,
    required this.onRefresh,
    required this.slivers,
  });

  final Future<void> Function() onRefresh;
  final List<Widget> slivers;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: [
            RefreshSliver(onRefresh: onRefresh),
            ...slivers,
          ],
        ),
      ),
    ),
  );
}
