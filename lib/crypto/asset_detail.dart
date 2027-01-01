import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:x_rate/api/crypto_api.dart';
import 'package:x_rate/theme/refresh_sliver.dart';

class AssetDetail extends StatefulWidget {
  const AssetDetail({
    super.key,
    required this.asset,
    required this.loadHistory,
    this.refreshHistory,
    this.reloadAsset,
    this.favorite = false,
    this.toggleFavorite,
  });

  final CryptoModel asset;
  final Future<List<PricePoint>> Function(int days) loadHistory;
  final Future<List<PricePoint>> Function(int days)? refreshHistory;
  final Future<CryptoModel?> Function()? reloadAsset;
  final bool favorite;
  final Future<bool> Function()? toggleFavorite;

  @override
  State<AssetDetail> createState() => _AssetDetailState();
}

class _AssetDetailState extends State<AssetDetail> {
  static const periods = {
    '1H': 0,
    '24H': 1,
    '7D': 7,
    '1M': 30,
    '3M': 90,
    '1Y': 365,
  };
  int _days = 1;
  int? _selected;
  final _hapticClock = Stopwatch()..start();
  int _lastHaptic = -100;
  bool _zoomMode = false;
  late Future<({int days, List<PricePoint> points})> _history;
  late bool _favorite = widget.favorite;
  bool _savingFavorite = false;
  CryptoModel? _updatedAsset;

  Future<void> _refresh() async {
    final days = _days;
    final history = _fetch(days, refresh: true);
    setState(() {
      _selected = null;
      _history = history;
    });
    await Future.wait<void>([
      history.then<void>((_) {}, onError: (Object _) {}),
      if (widget.reloadAsset != null)
        () async {
          try {
            final asset = await widget.reloadAsset!();
            if (mounted && asset != null) setState(() => _updatedAsset = asset);
          } catch (_) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Could not refresh market price.'),
                ),
              );
            }
          }
        }(),
    ]);
  }

  Future<void> _toggleFavorite() async {
    setState(() => _savingFavorite = true);
    final favorite = await widget.toggleFavorite!();
    if (!mounted) return;
    setState(() {
      _favorite = favorite;
      _savingFavorite = false;
    });
  }

  @override
  void initState() {
    super.initState();
    _history = _fetch(_days);
  }

  Future<({int days, List<PricePoint> points})> _fetch(
    int days, {
    bool refresh = false,
  }) async {
    final loader = refresh
        ? widget.refreshHistory ?? widget.loadHistory
        : widget.loadHistory;
    final points = await loader(days == 0 ? 1 : days);
    if (days != 0) return (days: days, points: points);
    final now = DateTime.now();
    final cutoff = now.subtract(const Duration(hours: 1));
    return (
      days: days,
      points: points
          .where(
            (point) => !point.time.isBefore(cutoff) && !point.time.isAfter(now),
          )
          .toList(),
    );
  }

  void _load(int days) => setState(() {
    if (days != _days) HapticFeedback.selectionClick();
    _days = days;
    _selected = null;
    _history = _fetch(days);
  });

  String _price(double value) => '\$${value.toStringAsPrecision(6)}';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final asset = _updatedAsset ?? widget.asset;
    return Scaffold(
      appBar: AppBar(
        title: Text(asset.assetName ?? asset.name),
        actions: [
          if (widget.toggleFavorite != null)
            IconButton(
              tooltip: _favorite ? 'Remove from favorites' : 'Add to favorites',
              isSelected: _favorite,
              selectedIcon: const Icon(Icons.star_rounded),
              icon: const Icon(Icons.star_outline_rounded),
              onPressed: _savingFavorite ? null : _toggleFavorite,
            ),
        ],
      ),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          RefreshSliver(onRefresh: _refresh),
          SliverPadding(
            padding: const EdgeInsets.all(24),
            sliver: SliverList.list(
              children: [
                Text(
                  'MARKET PRICE · USD',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.primary,
                    letterSpacing: 1.8,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _price(asset.price),
                  style: theme.textTheme.displayLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                    letterSpacing: -2,
                  ),
                ),
                if (asset.percent case final change?)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Chip(
                      label: Text('${change.toStringAsFixed(2)}% · 24h'),
                      backgroundColor:
                          (change >= 0
                                  ? theme.colorScheme.tertiary
                                  : theme.colorScheme.error)
                              .withValues(alpha: .12),
                    ),
                  ),
                if (asset.change24h case final change?)
                  Text(
                    '${change >= 0 ? '+' : '−'}${_price(change.abs())} over 24 hours',
                  ),
                const SizedBox(height: 24),
                const SizedBox(height: 8),
                const SizedBox(height: 16),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final period in periods.entries)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 6),
                          child: ChoiceChip(
                            label: Text(period.key),
                            selected: period.value == _days,
                            onSelected: (selected) {
                              if (selected && period.value != _days) {
                                _load(period.value);
                              }
                            },
                          ),
                        ),
                    ],
                  ),
                ),
                FutureBuilder<({int days, List<PricePoint> points})>(
                  future: _history,
                  builder: (context, snapshot) {
                    final loading =
                        snapshot.connectionState != ConnectionState.done;
                    if (loading && (snapshot.data?.points.length ?? 0) < 2) {
                      return const SizedBox(
                        height: 190,
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    if (!loading && snapshot.hasError) {
                      return OutlinedButton(
                        onPressed: () => _load(_days),
                        child: const Text('History unavailable · Retry'),
                      );
                    }
                    final points = snapshot.data?.points ?? [];
                    if (points.length < 2) {
                      return const Text('No chart data for this period.');
                    }
                    final selected = _selected ?? points.length - 1;
                    final point = points[selected];
                    final values = points.map((point) => point.price).toList()
                      ..sort();
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (loading) ...[
                          Text(
                            'Loading ${periods.keys.firstWhere((key) => periods[key] == _days)}'
                            ' · showing ${periods.keys.firstWhere((key) => periods[key] == snapshot.data!.days)}',
                          ),
                          const LinearProgressIndicator(),
                        ],
                        Text(
                          _selected == null
                              ? 'Latest quote · ${_price(asset.price)}'
                              : '\$${point.price} · ${point.time.toUtc().toIso8601String()}',
                        ),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: FilterChip(
                            label: const Text('Zoom / pan'),
                            selected: _zoomMode,
                            onSelected: (enabled) => setState(() {
                              _zoomMode = enabled;
                              _selected = null;
                            }),
                          ),
                        ),
                        SizedBox(
                          height: 245,
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(begin: .3, end: 1),
                            key: ValueKey(snapshot.data?.days),
                            duration: MediaQuery.disableAnimationsOf(context)
                                ? Duration.zero
                                : const Duration(milliseconds: 220),
                            builder: (_, opacity, child) =>
                                Opacity(opacity: opacity, child: child),
                            child: LineChart(
                              key: ValueKey((snapshot.data?.days, _zoomMode)),
                              _chartData(
                                context,
                                points,
                                values.first,
                                values.last,
                                loading,
                              ),
                              duration: Duration.zero,
                              transformationConfig: FlTransformationConfig(
                                scaleAxis: _zoomMode
                                    ? FlScaleAxis.horizontal
                                    : FlScaleAxis.none,
                                panEnabled: _zoomMode,
                                scaleEnabled: _zoomMode,
                              ),
                            ),
                          ),
                        ),
                        Text(
                          'Low ${_price(values.first)} · High ${_price(values.last)}',
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 24),
                if (asset.rank case final rank?)
                  ListTile(
                    title: const Text('Market rank'),
                    trailing: Text('#$rank'),
                  ),
                if (asset.marketCap case final cap?)
                  ListTile(
                    title: const Text('Market cap'),
                    trailing: Text(_price(cap)),
                  ),
                if (asset.volume24h case final volume?)
                  ListTile(
                    title: const Text('24h volume'),
                    trailing: Text(_price(volume)),
                  ),
                const Text('Market data: CoinGecko'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  LineChartData _chartData(
    BuildContext context,
    List<PricePoint> points,
    double low,
    double high,
    bool loading,
  ) {
    final colors = Theme.of(context).colorScheme;
    final start = points.first.time.millisecondsSinceEpoch;
    final spots = [
      for (final point in points)
        FlSpot(
          (point.time.millisecondsSinceEpoch - start) / 60000,
          point.price,
        ),
    ];
    final padding = high > low ? (high - low) * .12 : high.abs() * .02 + 1e-8;
    String timestamp(int index) => points[index].time.toUtc().toIso8601String();
    return LineChartData(
      minY: low - padding,
      maxY: high + padding,
      borderData: FlBorderData(show: false),
      gridData: const FlGridData(drawVerticalLine: false),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(),
        leftTitles: const AxisTitles(),
        rightTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 56,
            minIncluded: false,
            maxIncluded: false,
            getTitlesWidget: (value, _) => Text(
              value.toStringAsPrecision(4),
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 24,
            interval: (spots.last.x / 3).clamp(1, double.infinity).toDouble(),
            maxIncluded: false,
            getTitlesWidget: (value, meta) {
              final date = DateTime.fromMillisecondsSinceEpoch(
                start + (value * 60000).round(),
              );
              final localizations = MaterialLocalizations.of(context);
              return SideTitleWidget(
                meta: meta,
                child: Text(
                  spots.last.x <= 1440
                      ? localizations.formatTimeOfDay(
                          TimeOfDay.fromDateTime(date),
                        )
                      : localizations.formatCompactDate(date),
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              );
            },
          ),
        ),
      ),
      lineBarsData: [
        LineChartBarData(
          spots: spots,
          color: colors.primary,
          barWidth: 2,
          isCurved: true,
          preventCurveOverShooting: true,
          dotData: const FlDotData(show: false),
          belowBarData: BarAreaData(
            show: true,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                colors.primary.withValues(alpha: .25),
                Colors.transparent,
              ],
            ),
          ),
        ),
      ],
      lineTouchData: LineTouchData(
        enabled: !loading && !_zoomMode,
        getTouchLineStart: (_, _) => -double.infinity,
        getTouchLineEnd: (_, _) => double.infinity,
        touchCallback: (event, response) {
          if (!event.isInterestedForInteractions) return;
          final hits = response?.lineBarSpots;
          if (hits == null || hits.isEmpty) return;
          final index = hits.first.spotIndex;
          if (index == _selected) return;
          final now = _hapticClock.elapsedMilliseconds;
          if (now - _lastHaptic >= 85) {
            _lastHaptic = now;
            HapticFeedback.selectionClick();
          }
          setState(() => _selected = index);
        },
        touchTooltipData: LineTouchTooltipData(
          fitInsideHorizontally: true,
          fitInsideVertically: true,
          maxContentWidth: 240,
          getTooltipColor: (_) => colors.inverseSurface,
          getTooltipItems: (hits) => [
            for (final hit in hits)
              LineTooltipItem(
                '\$${points[hit.spotIndex].price}\n${timestamp(hit.spotIndex)}',
                TextStyle(color: colors.onInverseSurface),
              ),
          ],
        ),
      ),
    );
  }
}
