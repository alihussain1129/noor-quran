import 'dart:async';

import 'package:flutter/widgets.dart';

/// Rebuilds every second with the current time. When [fixed] is set (tests)
/// it shows that time and never ticks.
class NowTicker extends StatefulWidget {
  const NowTicker({super.key, this.fixed, required this.builder});
  final DateTime? fixed;
  final Widget Function(BuildContext context, DateTime now) builder;

  @override
  State<NowTicker> createState() => _NowTickerState();
}

class _NowTickerState extends State<NowTicker> {
  late DateTime _now = widget.fixed ?? DateTime.now();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.fixed == null) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _now = DateTime.now());
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, widget.fixed ?? _now);
}
