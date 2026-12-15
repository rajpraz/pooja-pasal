import 'package:flutter/material.dart';

/// Gives [child] one quick bounce when [count] goes up (an item landed in
/// the cart). Nothing on first build, and nothing with "reduce motion" on.
class CountPop extends StatefulWidget {
  final int count;
  final Widget child;

  const CountPop({super.key, required this.count, required this.child});

  @override
  State<CountPop> createState() => _CountPopState();
}

class _CountPopState extends State<CountPop>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 360));
  late final _scale = TweenSequence<double>([
    TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 1.28)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 35),
    TweenSequenceItem(
        tween: Tween(begin: 1.28, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 65),
  ]).animate(_controller);

  @override
  void didUpdateWidget(CountPop old) {
    super.didUpdateWidget(old);
    if (widget.count > old.count &&
        !(MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ScaleTransition(scale: _scale, child: widget.child);
}
