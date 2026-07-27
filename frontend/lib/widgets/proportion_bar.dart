import 'package:flutter/material.dart';

/// A labeled multi-segment horizontal proportion bar -- clearer than a pie
/// for a categorical split with a legend chip per segment (identity is never
/// color-alone). Shared by the Admin overview and the Production insights.
class ProportionBar extends StatelessWidget {
  const ProportionBar({super.key, required this.segments});
  final List<Segment> segments;

  @override
  Widget build(BuildContext context) {
    final total = segments.fold<int>(0, (sum, s) => sum + s.value);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 12,
            child: total == 0
                ? Container(color: Theme.of(context).colorScheme.surfaceContainerHighest)
                : Row(
                    children: [
                      for (final s in segments)
                        if (s.value > 0)
                          Expanded(
                            flex: s.value,
                            child: Container(
                              color: s.color,
                              margin: const EdgeInsets.symmetric(horizontal: 1),
                            ),
                          ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 16,
          runSpacing: 8,
          children: [
            for (final s in segments)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(width: 10, height: 10, decoration: BoxDecoration(color: s.color, shape: BoxShape.circle)),
                  const SizedBox(width: 6),
                  Text('${s.label} · ${s.value}', style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

class Segment {
  const Segment(this.label, this.value, this.color);
  final String label;
  final int value;
  final Color color;
}
