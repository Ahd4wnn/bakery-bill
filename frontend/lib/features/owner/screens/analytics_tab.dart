import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../services/owner_service.dart';
import '../../../theme.dart';
import '../../../widgets/bounded_content.dart';

class AnalyticsTab extends ConsumerWidget {
  const AnalyticsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final analyticsAsync = ref.watch(bakeryAnalyticsProvider);

    return RefreshIndicator(
      onRefresh: () => ref.refresh(bakeryAnalyticsProvider.future),
      child: analyticsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('$err')),
        data: (data) => BoundedContent(
          maxWidth: 1000,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _StatGrid(data: data),
                const SizedBox(height: 16),
                _SalesTrendCard(data: data),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final paymentCard = _PaymentBreakdownCard(data: data);
                    final topProductsCard = _TopProductsCard(data: data);
                    if (constraints.maxWidth > 640) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: paymentCard),
                          const SizedBox(width: 16),
                          Expanded(child: topProductsCard),
                        ],
                      );
                    }
                    return Column(
                      children: [paymentCard, const SizedBox(height: 16), topProductsCard],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 14-day bill volume for this bakery -- the daily rhythm of the business at
/// a glance, styled the same as the Admin platform-wide trend chart so the
/// visual language is consistent across roles.
class _SalesTrendCard extends StatelessWidget {
  const _SalesTrendCard({required this.data});
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final rawTrend = (data['salesTrend'] as List?) ?? const [];
    final points = rawTrend.map((e) => _TrendPoint.fromJson(e as Map<String, dynamic>)).toList();
    var maxCount = 0;
    for (final p in points) {
      if (p.count > maxCount) maxCount = p.count;
    }
    final hasActivity = maxCount > 0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Sales — last 14 days', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Daily bill count for your bakery',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 200,
              child: !hasActivity
                  ? Center(
                      child: Text(
                        'No bills recorded in this window yet',
                        style: TextStyle(color: colorScheme.onSurfaceVariant),
                      ),
                    )
                  : LineChart(
                      LineChartData(
                        minY: 0,
                        maxY: (maxCount * 1.3).clamp(4, double.infinity),
                        gridData: FlGridData(
                          drawVerticalLine: false,
                          horizontalInterval: (maxCount / 4).clamp(1, double.infinity),
                          getDrawingHorizontalLine: (_) =>
                              FlLine(color: colorScheme.outlineVariant.withValues(alpha: 0.3), strokeWidth: 1),
                        ),
                        titlesData: FlTitlesData(
                          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 32,
                              interval: (maxCount / 4).clamp(1, double.infinity),
                              getTitlesWidget: (value, meta) => Text(
                                value.toInt().toString(),
                                style: TextStyle(fontSize: 11, color: colorScheme.onSurfaceVariant),
                              ),
                            ),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 28,
                              interval: 1,
                              getTitlesWidget: (value, meta) {
                                final i = value.toInt();
                                if (i < 0 || i >= points.length) return const SizedBox.shrink();
                                final isLast = i == points.length - 1;
                                final showByInterval = i % 3 == 0 && i < points.length - 2;
                                if (!isLast && !showByInterval) return const SizedBox.shrink();
                                return Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    DateFormat('d MMM').format(points[i].date),
                                    style: TextStyle(fontSize: 10, color: colorScheme.onSurfaceVariant),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        borderData: FlBorderData(show: false),
                        lineTouchData: LineTouchData(
                          touchTooltipData: LineTouchTooltipData(
                            getTooltipColor: (_) => colorScheme.surfaceContainerHigh,
                            getTooltipItems: (spots) => spots.map((spot) {
                              final point = points[spot.x.toInt()];
                              return LineTooltipItem(
                                '${DateFormat('EEE, d MMM').format(point.date)}\n${point.count} bill(s) · ₹${point.revenue.toStringAsFixed(0)}',
                                TextStyle(color: colorScheme.onSurface, fontSize: 12),
                              );
                            }).toList(),
                          ),
                        ),
                        lineBarsData: [
                          LineChartBarData(
                            spots: [
                              for (var i = 0; i < points.length; i++) FlSpot(i.toDouble(), points[i].count.toDouble()),
                            ],
                            isCurved: true,
                            curveSmoothness: 0.25,
                            color: ChartColors.blue,
                            barWidth: 2.5,
                            dotData: const FlDotData(show: false),
                            belowBarData: BarAreaData(
                              show: true,
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [ChartColors.blue.withValues(alpha: 0.28), ChartColors.blue.withValues(alpha: 0.0)],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrendPoint {
  const _TrendPoint({required this.date, required this.count, required this.revenue});

  final DateTime date;
  final int count;
  final double revenue;

  factory _TrendPoint.fromJson(Map<String, dynamic> json) {
    return _TrendPoint(
      date: DateTime.parse(json['date'] as String),
      count: (json['count'] as num).toInt(),
      revenue: double.parse((json['revenue'] ?? 0).toString()),
    );
  }
}

class _TopProduct {
  const _TopProduct({required this.name, required this.revenue});

  final String name;
  final double revenue;

  factory _TopProduct.fromJson(Map<String, dynamic> json) {
    return _TopProduct(
      name: json['name'] as String,
      revenue: double.parse((json['revenue'] ?? 0).toString()),
    );
  }
}

/// Ranked horizontal bars for the top 5 revenue-generating items over the
/// last 30 days -- an at-a-glance read of what's actually selling, using the
/// same ranked-bar visual language as the Production workspace's insights.
class _TopProductsCard extends StatelessWidget {
  const _TopProductsCard({required this.data});
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rawProducts = (data['topProducts'] as List?) ?? const [];
    final products = rawProducts.map((e) => _TopProduct.fromJson(e as Map<String, dynamic>)).toList();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Top-selling items', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'By revenue, last 30 days',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            if (products.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text('No sales recorded in this window yet', style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
              )
            else ...[
              for (var i = 0; i < products.length; i++) ...[
                _RankedBarRow(
                  rank: i + 1,
                  label: products[i].name,
                  value: products[i].revenue,
                  fraction: products[i].revenue / products.first.revenue,
                  color: ChartColors.categorical[i % ChartColors.categorical.length],
                ),
                if (i != products.length - 1) const SizedBox(height: 10),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _RankedBarRow extends StatelessWidget {
  const _RankedBarRow({required this.rank, required this.label, required this.value, required this.fraction, required this.color});
  final int rank;
  final String label;
  final double value;
  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 20,
          child: Text('$rank', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ),
        SizedBox(
          width: 110,
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: fraction),
              duration: const Duration(milliseconds: 450),
              curve: Curves.easeOutCubic,
              builder: (context, animatedFraction, _) => Stack(
                children: [
                  Container(height: 10, color: theme.colorScheme.surfaceContainerHighest),
                  FractionallySizedBox(widthFactor: animatedFraction.clamp(0, 1), child: Container(height: 10, color: color)),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 70,
          child: Text('₹${value.toStringAsFixed(0)}', textAlign: TextAlign.right, style: theme.textTheme.bodySmall),
        ),
      ],
    );
  }
}

class _PaymentBreakdownCard extends StatelessWidget {
  const _PaymentBreakdownCard({required this.data});
  final Map<String, dynamic> data;

  double _d(String key) => double.parse((data[key] ?? 0).toString());

  @override
  Widget build(BuildContext context) {
    final cash = _d('cashCollected');
    final upi = _d('upiCollected');
    final total = cash + upi;
    final colorScheme = Theme.of(context).colorScheme;

    if (total <= 0) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Center(child: Text('No collections yet', style: Theme.of(context).textTheme.bodyMedium)),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Payment method breakdown', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 16),
            SizedBox(
              height: 180,
              child: Row(
                children: [
                  Expanded(
                    child: PieChart(
                      PieChartData(
                        centerSpaceRadius: 36,
                        sectionsSpace: 2,
                        sections: [
                          PieChartSectionData(
                            value: cash,
                            color: colorScheme.primary,
                            title: total > 0 ? '${(cash / total * 100).round()}%' : '',
                            radius: 60,
                            titleStyle: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                          PieChartSectionData(
                            value: upi,
                            color: colorScheme.tertiary,
                            title: total > 0 ? '${(upi / total * 100).round()}%' : '',
                            radius: 60,
                            titleStyle: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _LegendRow(color: colorScheme.primary, label: 'Cash', amount: cash),
                        const SizedBox(height: 8),
                        _LegendRow(color: colorScheme.tertiary, label: 'UPI', amount: upi),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({required this.color, required this.label, required this.amount});
  final Color color;
  final String label;
  final double amount;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(width: 12, height: 12, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: Theme.of(context).textTheme.bodyMedium),
              Text('₹${amount.toStringAsFixed(2)}', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatGrid extends StatelessWidget {
  const _StatGrid({required this.data});
  final Map<String, dynamic> data;

  double _d(String key) => double.parse((data[key] ?? 0).toString());
  int _i(String key) => (data[key] as num? ?? 0).toInt();

  @override
  Widget build(BuildContext context) {
    final cards = [
      _StatCardData(
        label: 'Products',
        value: '${_i('totalProducts')}',
        subtitle: '${_i('totalCategories')} categories',
        icon: Icons.inventory_2_outlined,
        color: ChartColors.blue,
      ),
      _StatCardData(label: 'Units in stock', value: '${_i('unitsInStock')}', icon: Icons.warehouse_outlined, color: ChartColors.aqua),
      _StatCardData(label: 'Out of stock', value: '${_i('outOfStock')}', icon: Icons.remove_shopping_cart_outlined, color: ChartColors.statusCritical),
      _StatCardData(label: 'Running low', value: '${_i('runningLow')}', icon: Icons.warning_amber_outlined, color: ChartColors.statusWarning),
      _StatCardData(
        label: 'Sales today',
        value: '₹${_d('salesTodayAmount').toStringAsFixed(2)}',
        subtitle: '${_i('salesTodayCount')} bill(s)',
        icon: Icons.point_of_sale,
        color: ChartColors.green,
      ),
      _StatCardData(
        label: 'Sales (7 days)',
        value: '₹${_d('sales7DaysAmount').toStringAsFixed(2)}',
        subtitle: '${_i('sales7DaysCount')} bill(s)',
        icon: Icons.trending_up,
        color: ChartColors.orange,
      ),
      _StatCardData(label: 'Cash collected', value: '₹${_d('cashCollected').toStringAsFixed(2)}', icon: Icons.payments_outlined, color: ChartColors.yellow),
      _StatCardData(label: 'UPI collected', value: '₹${_d('upiCollected').toStringAsFixed(2)}', icon: Icons.qr_code, color: ChartColors.magenta),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = (constraints.maxWidth / 220).floor().clamp(2, 4);
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: cards.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.4,
          ),
          itemBuilder: (context, index) => _StatCard(data: cards[index]),
        );
      },
    );
  }
}

class _StatCardData {
  const _StatCardData({required this.label, required this.value, required this.icon, required this.color, this.subtitle});
  final String label;
  final String value;
  final String? subtitle;
  final IconData icon;
  final Color color;
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.data});
  final _StatCardData data;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: data.color.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(data.icon, color: data.color, size: 20),
            ),
            Text(data.value, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(data.label, style: Theme.of(context).textTheme.bodyMedium),
            if (data.subtitle != null)
              Text(data.subtitle!, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colorScheme.outline), maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }
}
