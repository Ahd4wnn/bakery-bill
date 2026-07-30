import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../models/admin_overview.dart';
import '../../../services/admin_service.dart';
import '../../../theme.dart';
import '../../../widgets/bounded_content.dart';
import '../../../widgets/proportion_bar.dart';

/// Platform-wide, at-a-glance numbers for the Admin: how many bakeries are
/// on the platform, how much staff and how many customers they collectively
/// have, and total sales volume -- the essential "is everything healthy"
/// snapshot before drilling into individual bakeries.
class OverviewTab extends ConsumerWidget {
  const OverviewTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overviewAsync = ref.watch(adminOverviewProvider);

    return RefreshIndicator(
      onRefresh: () => ref.refresh(adminOverviewProvider.future),
      child: overviewAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('$err')),
        data: (overview) => BoundedContent(
          maxWidth: 1000,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _StatGrid(overview: overview),
              const SizedBox(height: 16),
              _SalesTrendCard(overview: overview),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _StaffCompositionCard(overview: overview)),
                  const SizedBox(width: 16),
                  Expanded(child: _BakeryStatusCard(overview: overview)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatGrid extends StatelessWidget {
  const _StatGrid({required this.overview});
  final AdminOverview overview;

  @override
  Widget build(BuildContext context) {
    final cards = <_StatCardData>[
      _StatCardData(
        label: 'Bakeries',
        value: '${overview.totalBakeries}',
        subtitle: '${overview.activeBakeries} active',
        icon: Icons.storefront_outlined,
        color: ChartColors.blue,
      ),
      _StatCardData(
        label: 'Bakery owners',
        value: '${overview.totalOwners}',
        subtitle: '${overview.activeOwners} active',
        icon: Icons.person_outline,
        color: ChartColors.magenta,
      ),
      _StatCardData(
        label: 'Salespeople',
        value: '${overview.totalSalespeople}',
        icon: Icons.point_of_sale,
        color: ChartColors.blue,
      ),
      _StatCardData(
        label: 'Production staff',
        value: '${overview.totalProductionStaff}',
        icon: Icons.inventory_2_outlined,
        color: ChartColors.green,
      ),
      _StatCardData(
        label: 'Customers',
        value: '${overview.totalCustomers}',
        subtitle: 'across all bakeries',
        icon: Icons.people_outline,
        color: ChartColors.aqua,
      ),
      _StatCardData(
        label: 'Bills generated',
        value: '${overview.totalSales}',
        subtitle: 'all-time',
        icon: Icons.receipt_long_outlined,
        color: ChartColors.yellow,
      ),
      _StatCardData(
        label: 'Total revenue',
        value: '₹${_compact(overview.totalRevenue)}',
        subtitle: 'all-time, all bakeries',
        icon: Icons.trending_up,
        color: ChartColors.orange,
      ),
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

String _compact(double value) {
  if (value >= 10000000) return '${(value / 10000000).toStringAsFixed(2)}Cr';
  if (value >= 100000) return '${(value / 100000).toStringAsFixed(2)}L';
  if (value >= 1000) return '${(value / 1000).toStringAsFixed(1)}K';
  return value.toStringAsFixed(0);
}

class _StatCardData {
  const _StatCardData({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.subtitle,
  });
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
            Text(
              data.value,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(data.label, style: Theme.of(context).textTheme.bodyMedium),
            if (data.subtitle != null)
              Text(
                data.subtitle!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
      ),
    );
  }
}

/// 14-day bill volume, one series (count) on one axis -- revenue rides along
/// as tooltip detail rather than a second axis. A single series needs no
/// legend box; the title names it.
class _SalesTrendCard extends StatelessWidget {
  const _SalesTrendCard({required this.overview});
  final AdminOverview overview;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final points = overview.salesTrend;
    final maxCount = points.map((p) => p.count).fold(0, (a, b) => a > b ? a : b);
    final hasActivity = maxCount > 0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Bills generated — last 14 days', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Daily bill count across every bakery on the platform',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 220,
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
                                // Thin out labels so 14 days don't collide -- the interval-based
                                // label backs off near the end so it doesn't sit next to the
                                // always-shown last label.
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

class _StaffCompositionCard extends StatelessWidget {
  const _StaffCompositionCard({required this.overview});
  final AdminOverview overview;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Staff composition', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              '${overview.totalStaff} staff across all bakeries',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            ProportionBar(
              segments: [
                Segment('Salespeople', overview.totalSalespeople, ChartColors.blue),
                Segment('Production staff', overview.totalProductionStaff, ChartColors.green),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _BakeryStatusCard extends StatelessWidget {
  const _BakeryStatusCard({required this.overview});
  final AdminOverview overview;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Bakery status', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              '${overview.totalBakeries} ${overview.totalBakeries == 1 ? 'bakery' : 'bakeries'} on the platform',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            ProportionBar(
              segments: [
                Segment('Active', overview.activeBakeries, ChartColors.statusGood),
                Segment('Inactive', overview.inactiveBakeries, Theme.of(context).colorScheme.outline),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
