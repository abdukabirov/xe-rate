import 'refresh_sliver.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'rates_skeleton.dart';

class RateWatchlist extends StatefulWidget {
  const RateWatchlist({
    super.key,
    required this.title,
    required this.valueHeading,
    required this.onRefresh,
    required this.isRefreshing,
    required this.error,
    required this.itemCount,
    required this.itemBuilder,
    required this.searchLabel,
    required this.favoritesKey,
    required this.itemId,
    this.overview,
    this.openItem,
    this.settings,
    this.controls,
    this.emptyMessage = 'No rates available.',
  });

  final String title;
  final String valueHeading;
  final Future<void> Function() onRefresh;
  final bool isRefreshing;
  final String? error;
  final int? itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final String Function(int index) searchLabel;
  final String favoritesKey;
  final String Function(int index) itemId;
  final Widget? overview;
  final void Function(BuildContext, int, bool, Future<bool> Function()?)?
  openItem;
  final Widget? settings;
  final Widget? controls;
  final String emptyMessage;

  @override
  State<RateWatchlist> createState() => _RateWatchlistState();
}

class _RateWatchlistState extends State<RateWatchlist> {
  final _searchController = TextEditingController();
  String _query = '';
  SharedPreferences? _preferences;
  Set<String> _favorites = {};
  bool _favoritesOnly = false;
  bool _savingFavorite = false;

  @override
  void initState() {
    super.initState();
    _loadFavorites();
  }

  Future<void> _loadFavorites() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      if (!mounted) return;
      final saved = preferences.getStringList(widget.favoritesKey);
      setState(() {
        _preferences = preferences;
        _favorites = {...?saved};
      });
    } on Exception {
      // The rates list remains available when local storage is unavailable.
    }
  }

  Future<bool> _toggleFavorite(String id) async {
    final preferences = _preferences;
    if (preferences == null || _savingFavorite) return _favorites.contains(id);
    final updated = {..._favorites};
    if (!updated.remove(id)) updated.add(id);
    setState(() => _savingFavorite = true);
    var saved = false;
    try {
      saved = await preferences.setStringList(
        widget.favoritesKey,
        updated.toList(),
      );
    } on Exception {
      // Keep the displayed selection if the write fails.
    }
    if (!mounted) return _favorites.contains(id);
    setState(() {
      _savingFavorite = false;
      if (saved) _favorites = updated;
    });
    if (!saved) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Could not save favorite')));
    }
    return _favorites.contains(id);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final count = widget.itemCount;
    final hasRates = count != null && count > 0;
    final indices = [
      for (var index = 0; index < (count ?? 0); index++)
        if ((!_favoritesOnly || _favorites.contains(widget.itemId(index))) &&
            (_query.isEmpty ||
                widget.searchLabel(index).toLowerCase().contains(_query)))
          index,
    ];
    final error = widget.error;

    return Scaffold(
      appBar: AppBar(
        title: const Text('XE Rate'),
        actions: [
          if (widget.settings != null)
            Builder(
              builder: (context) => IconButton(
                tooltip: 'Open settings',
                onPressed: () => Scaffold.of(context).openEndDrawer(),
                icon: const Icon(Icons.tune_rounded),
              ),
            ),
        ],
      ),
      endDrawer: widget.settings,
      body: RefreshScrollView(
        onRefresh: widget.onRefresh,
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
              child: Semantics(
                header: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'DIGITAL ASSETS',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.primary,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Markets',
                      style: theme.textTheme.displaySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (count != null && widget.overview != null)
            SliverToBoxAdapter(child: widget.overview),
          if (hasRates) ...[
            SliverToBoxAdapter(
              key: const ValueKey('rate-search'),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    labelText: 'Search by name or code',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchController.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            onPressed: _clearSearch,
                            icon: const Icon(Icons.close_rounded),
                          ),
                  ),
                  textInputAction: TextInputAction.search,
                  onChanged: (value) => setState(() {
                    _query = value.trim().toLowerCase();
                  }),
                ),
              ),
            ),
            if (widget.controls != null)
              SliverToBoxAdapter(child: widget.controls),
            if (_preferences != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FilterChip(
                      label: const Text('Favorites'),
                      avatar: _favoritesOnly
                          ? null
                          : const Icon(Icons.star_outline_rounded),
                      selected: _favoritesOnly,
                      onSelected: (value) => setState(() {
                        _favoritesOnly = value;
                      }),
                    ),
                  ),
                ),
              ),
            if (error != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Material(
                    color: theme.colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(14),
                    child: ListTile(
                      textColor: theme.colorScheme.onErrorContainer,
                      iconColor: theme.colorScheme.onErrorContainer,
                      leading: const Icon(Icons.cloud_off_outlined),
                      title: const Text(
                        'Could not refresh. Showing last loaded rates.',
                      ),
                      trailing: TextButton(
                        onPressed: widget.isRefreshing
                            ? null
                            : widget.onRefresh,
                        child: const Text('Retry'),
                      ),
                    ),
                  ),
                ),
              ),
            if (indices.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Icon(
                        _query.isEmpty ? Icons.star_outline : Icons.search_off,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _favoritesOnly && _query.isEmpty
                            ? 'No favorites in this list.'
                            : 'No matching results.',
                        textAlign: TextAlign.center,
                      ),
                      TextButton(
                        onPressed: _query.isEmpty
                            ? () => setState(() => _favoritesOnly = false)
                            : _clearSearch,
                        child: Text(
                          _query.isEmpty ? 'Show all rates' : 'Reset search',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
          if (!hasRates)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    if (count == null && error == null)
                      const RatesSkeleton()
                    else ...[
                      Text(
                        error ?? widget.emptyMessage,
                        textAlign: TextAlign.center,
                      ),
                      TextButton(
                        onPressed: widget.isRefreshing
                            ? null
                            : widget.onRefresh,
                        child: Text(error == null ? 'Refresh' : 'Retry'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          if (indices.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsetsDirectional.fromSTEB(
                  32,
                  0,
                  _preferences == null ? 32 : 80,
                  8,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text('Asset', style: theme.textTheme.bodySmall),
                    ),
                    Expanded(
                      child: Text(
                        widget.valueHeading,
                        textAlign: TextAlign.end,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              key: const ValueKey('rate-list'),
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              sliver: SliverList.builder(
                itemCount: indices.length,
                itemBuilder: (context, index) {
                  final itemIndex = indices[index];
                  final id = widget.itemId(itemIndex);
                  final favorite = _favorites.contains(id);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 1),
                    child: Material(
                      color: theme.cardColor,
                      clipBehavior: Clip.antiAlias,
                      borderRadius: BorderRadius.circular(0),
                      child: Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: widget.openItem == null
                                  ? null
                                  : () => widget.openItem!(
                                      context,
                                      itemIndex,
                                      favorite,
                                      _preferences == null
                                          ? null
                                          : () => _toggleFavorite(id),
                                    ),
                              child: widget.itemBuilder(context, itemIndex),
                            ),
                          ),
                          if (_preferences != null)
                            IconButton(
                              tooltip: favorite
                                  ? 'Remove from favorites'
                                  : 'Add to favorites',
                              isSelected: favorite,
                              selectedIcon: const Icon(Icons.star_rounded),
                              icon: const Icon(Icons.star_outline_rounded),
                              onPressed: _savingFavorite
                                  ? null
                                  : () => _toggleFavorite(id),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() => _query = '');
  }
}
