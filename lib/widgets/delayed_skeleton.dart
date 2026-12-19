import 'dart:async';

import 'package:flutter/material.dart';

/// A placeholder that waits a beat before it appears.
///
/// A skeleton that shows the instant a load starts flashes on every fast
/// request, which reads as a flicker rather than as progress. This holds the
/// placeholder back for [delay] and fades it in, so a load that finishes
/// quickly shows nothing at all while a slow one still says the page is
/// coming. The space is reserved either way, so nothing jumps when the real
/// content arrives.
class DelayedSkeleton extends StatefulWidget {
  const DelayedSkeleton({
    super.key,
    required this.child,
    this.delay = const Duration(milliseconds: 220),
    this.fade = const Duration(milliseconds: 180),
  });

  /// The skeleton, laid out in the shape of the content that is coming.
  final Widget child;

  /// How long the load may take before the placeholder is worth showing.
  final Duration delay;

  /// How long the placeholder takes to fade in once it is shown.
  final Duration fade;

  @override
  State<DelayedSkeleton> createState() => _DelayedSkeletonState();
}

class _DelayedSkeletonState extends State<DelayedSkeleton> {
  Timer? _timer;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.delay, () {
      if (mounted) setState(() => _visible = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: _visible ? 1 : 0,
        duration: widget.fade,
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
