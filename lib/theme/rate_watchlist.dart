import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class RateWatchlist extends StatelessWidget {
  const RateWatchlist({
    super.key,
    required this.title,
    required this.valueHeading,
    required this.onRefresh,
    required this.isRefreshing,
    required this.error,
    required this.itemCount,
    required this.itemBuilder,
  });

  final String title;
  final String valueHeading;
  final Future<void> Function() onRefresh;
  final bool isRefreshing;
  final String? error;
  final int? itemCount;
  final IndexedWidgetBuilder itemBuilder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final count = itemCount;

    return Scaffold(
      appBar: AppBar(title: const Text('XE Rate')),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              slivers: [
                CupertinoSliverRefreshControl(onRefresh: onRefresh),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
                    child: Semantics(
                      header: true,
                      child: Text(title, style: theme.textTheme.headlineMedium),
                    ),
                  ),
                ),
                if (count == null || count == 0 || error != null)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          if (count == null && error == null)
                            const CircularProgressIndicator(
                              semanticsLabel: 'Loading rates',
                            )
                          else ...[
                            Text(
                              error ?? 'No rates available.',
                              textAlign: TextAlign.center,
                            ),
                            TextButton(
                              onPressed: isRefreshing ? null : onRefresh,
                              child: Text(error == null ? 'Refresh' : 'Retry'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                if (count != null && count > 0) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(32, 0, 32, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Asset',
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              valueHeading,
                              textAlign: TextAlign.end,
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    sliver: SliverList.builder(
                      itemCount: count,
                      itemBuilder: (context, index) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: itemBuilder(context, index),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
