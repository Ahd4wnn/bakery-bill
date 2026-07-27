import 'dart:async';

import 'package:flutter/material.dart';

/// A transient banner that slides in from the top of the screen and
/// auto-dismisses after [duration] -- used in place of a bottom [SnackBar]
/// wherever a confirmation should be impossible to miss (e.g. "message sent")
/// without blocking the rest of the UI. Optionally carries a single action
/// button (e.g. "Email us").
///
/// Call [showTopBanner] with any [BuildContext] under a [Navigator]/[Overlay]
/// -- it inserts itself into the nearest [Overlay] and removes itself, so it
/// survives even if the calling widget is disposed first.
void showTopBanner(
  BuildContext context, {
  required String message,
  IconData icon = Icons.check_circle_outline,
  bool isError = false,
  Duration duration = const Duration(seconds: 3),
  String? actionLabel,
  VoidCallback? onAction,
}) {
  final overlay = Overlay.of(context, rootOverlay: true);
  final theme = Theme.of(context);
  late final OverlayEntry entry;
  final removed = Completer<void>();

  void remove() {
    if (removed.isCompleted) return;
    removed.complete();
    entry.remove();
  }

  entry = OverlayEntry(
    builder: (context) => _TopBannerWidget(
      message: message,
      icon: icon,
      isError: isError,
      duration: duration,
      actionLabel: actionLabel,
      onAction: onAction == null
          ? null
          : () {
              onAction();
              remove();
            },
      onDismiss: remove,
      theme: theme,
    ),
  );
  overlay.insert(entry);
}

class _TopBannerWidget extends StatefulWidget {
  const _TopBannerWidget({
    required this.message,
    required this.icon,
    required this.isError,
    required this.duration,
    required this.theme,
    this.actionLabel,
    this.onAction,
    required this.onDismiss,
  });

  final String message;
  final IconData icon;
  final bool isError;
  final Duration duration;
  final ThemeData theme;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback onDismiss;

  @override
  State<_TopBannerWidget> createState() => _TopBannerWidgetState();
}

class _TopBannerWidgetState extends State<_TopBannerWidget> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _controller.forward();
    _timer = Timer(widget.duration, _dismiss);
  }

  Future<void> _dismiss() async {
    _timer?.cancel();
    if (!mounted) return;
    await _controller.reverse();
    widget.onDismiss();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = widget.theme.colorScheme;
    final background = widget.isError ? colorScheme.errorContainer : colorScheme.primaryContainer;
    final foreground = widget.isError ? colorScheme.onErrorContainer : colorScheme.onPrimaryContainer;

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            return ClipRect(
              child: Align(
                alignment: Alignment.topCenter,
                heightFactor: _controller.value,
                child: Opacity(opacity: _controller.value, child: child),
              ),
            );
          },
          child: Material(
            color: Colors.transparent,
            child: GestureDetector(
              onTap: _dismiss,
              onVerticalDragEnd: (details) {
                if ((details.primaryVelocity ?? 0) < 0) _dismiss();
              },
              child: Container(
                margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 10, offset: const Offset(0, 4)),
                  ],
                ),
                child: Row(
                  children: [
                    Icon(widget.icon, size: 20, color: foreground),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(widget.message, style: TextStyle(color: foreground)),
                    ),
                    if (widget.actionLabel != null) ...[
                      const SizedBox(width: 8),
                      TextButton(
                        style: TextButton.styleFrom(foregroundColor: foreground),
                        onPressed: widget.onAction,
                        child: Text(widget.actionLabel!),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
