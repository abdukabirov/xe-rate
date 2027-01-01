import 'package:fl_chart/fl_chart.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:x_rate/api/currency_api.dart';
import 'package:x_rate/api/fx_history.dart';

String fxDate(DateTime date) => date.toIso8601String().substring(0, 10);

String formatFx(double rate) {
  if (rate < 0.000001) return rate.toStringAsExponential(3);
  return rate
      .toStringAsFixed(rate < 0.01 ? 6 : 4)
      .replaceFirst(RegExp(r'\.?0+$'), '');
}

class CurrencyPairPage extends StatefulWidget {
  const CurrencyPairPage({
    super.key,
    required this.pair,
    required this.history,
    required this.favorite,
    required this.onToggleFavorite,
    required this.canConvert,
  });

  final CurrencyModel pair;
  final FxHistory history;
  final bool favorite;
  final Future<bool> Function()? onToggleFavorite;
  final bool canConvert;

  @override
  State<CurrencyPairPage> createState() => _CurrencyPairPageState();
}

class _CurrencyPairPageState extends State<CurrencyPairPage> {
  static const _periods = {7: '1W', 30: '1M', 90: '3M', 365: '1Y'};
  int _days = 30;
  int? _selected;
  late Future<List<FxPoint>> _series;
  late bool _favorite = widget.favorite;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _series = _request();
  }

  Future<List<FxPoint>> _request() => widget.history.load(
    widget.pair.baseCode,
    widget.pair.targetCurrency,
    _days,
  );

  void _selectPeriod(int days) => setState(() {
    _days = days;
    _selected = null;
    _series = _request();
  });

  Future<void> _toggle() async {
    setState(() => _saving = true);
    final saved = await widget.onToggleFavorite!();
    if (!mounted) return;
    setState(() {
      if (saved) _favorite = !_favorite;
      _saving = false;
    });
    if (!saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save this pair.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pair = widget.pair;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text('${pair.baseCode} / ${pair.targetCurrency}'),
        actions: [
          if (widget.onToggleFavorite != null)
            IconButton(
              tooltip: _favorite ? 'Remove saved pair' : 'Save pair',
              onPressed: _saving ? null : _toggle,
              icon: Icon(_favorite ? Icons.star : Icons.star_border),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(pair.currencyName, style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            '1 ${pair.baseCode} = ${formatFx(pair.rate)} ${pair.targetCurrency}',
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 4),
          Text(
            'Open ER reference rate${pair.updatedAt == null ? '' : ' · ${fxDate(pair.updatedAt!)}'}',
          ),
          if (widget.canConvert) ...[
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Convert this pair'),
            ),
          ],
          const SizedBox(height: 32),
          Text('Daily rate history', style: theme.textTheme.titleLarge),
          const Text('Frankfurter · daily reference rates'),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: _periods.entries
                .map(
                  (period) => ChoiceChip(
                    label: Text(period.value),
                    selected: period.key == _days,
                    onSelected: (selected) {
                      if (selected && period.key != _days) {
                        _selectPeriod(period.key);
                      }
                    },
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 16),
          FutureBuilder<List<FxPoint>>(
            future: _series,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const SizedBox(
                  height: 180,
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snapshot.hasError) {
                return Column(
                  children: [
                    const Text('Could not load historical rates.'),
                    TextButton(
                      onPressed: () => _selectPeriod(_days),
                      child: const Text('Retry'),
                    ),
                  ],
                );
              }
              final points = snapshot.data ?? [];
              if (points.length < 2) {
                return const Text(
                  'There is not enough historical data for this period.',
                );
              }
              final index = _selected ?? points.length - 1;
              final point = points[index];
              final percent = (points.last.rate / points.first.rate - 1) * 100;
              final low = points.map((p) => p.rate).reduce(math.min);
              final high = points.map((p) => p.rate).reduce(math.max);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${formatFx(point.rate)} ${pair.targetCurrency} · ${fxDate(point.date)}',
                    style: theme.textTheme.titleMedium,
                  ),
                  Text(
                    'Period change: ${percent > 0 ? '+' : ''}${percent.toStringAsFixed(2)}%',
                  ),
                  Text('Low ${formatFx(low)} · High ${formatFx(high)}'),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 190,
                    child: LineChart(
                      LineChartData(
                        minY: low == high ? low * .99 : low,
                        maxY: low == high ? high * 1.01 : high,
                        borderData: FlBorderData(show: false),
                        titlesData: const FlTitlesData(show: false),
                        lineBarsData: [
                          LineChartBarData(
                            spots: [
                              for (final (i, p) in points.indexed)
                                FlSpot(i.toDouble(), p.rate),
                            ],
                            isCurved: true,
                            preventCurveOverShooting: true,
                            color: theme.colorScheme.primary,
                            dotData: const FlDotData(show: false),
                            belowBarData: BarAreaData(
                              show: true,
                              color: theme.colorScheme.primary.withValues(
                                alpha: .12,
                              ),
                            ),
                          ),
                        ],
                        lineTouchData: LineTouchData(
                          touchCallback: (event, response) {
                            final hits = response?.lineBarSpots;
                            if (event.isInterestedForInteractions &&
                                hits != null &&
                                hits.isNotEmpty) {
                              setState(() => _selected = hits.first.spotIndex);
                            }
                          },
                        ),
                      ),
                      duration: Duration.zero,
                    ),
                  ),
                  Semantics(
                    label: 'Select a historical date',
                    child: Slider(
                      value: index.toDouble(),
                      divisions: points.length - 1,
                      max: (points.length - 1).toDouble(),
                      label: fxDate(point.date),
                      semanticFormatterCallback: (value) =>
                          fxDate(points[value.round()].date),
                      onChanged: (value) =>
                          setState(() => _selected = value.round()),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
