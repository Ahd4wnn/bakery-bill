import 'package:flutter/material.dart';

/// Caps content width on tablets/web/desktop so lists and forms don't stretch
/// uncomfortably wide, while staying full-width on phones.
class BoundedContent extends StatelessWidget {
  const BoundedContent({super.key, required this.child, this.maxWidth = 700});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}
