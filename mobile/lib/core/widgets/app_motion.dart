import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:intl/intl.dart';

/// Preserve the full spoken value; animate only the visual representation.
class AnimatedTotal extends StatefulWidget {
  final int? value;
  final TextStyle style;
  final Key? textKey;
  const AnimatedTotal({
    super.key,
    required this.value,
    required this.style,
    this.textKey,
  });

  @override
  State<AnimatedTotal> createState() => _AnimatedTotalState();
}

class _AnimatedTotalState extends State<AnimatedTotal> {
  int? _previous;

  @override
  void didUpdateWidget(covariant AnimatedTotal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) _previous = oldWidget.value;
  }

  @override
  Widget build(BuildContext context) {
    final value = widget.value;
    if (value == null) {
      return Text('—', key: widget.textKey, style: widget.style);
    }
    final format = NumberFormat.decimalPattern();
    return Semantics(
      label: format.format(value),
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween(
          begin: (_previous ?? value).toDouble(),
          end: value.toDouble(),
        ),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
        builder: (_, current, _) => Text(
          format.format(current.round()),
          key: widget.textKey,
          style: widget.style,
        ),
      ),
    );
  }
}

/// Animate the active tab without replacing its navigator or scroll state.
class TabMotion extends StatefulWidget {
  final int index;
  final Widget child;
  const TabMotion({super.key, required this.index, required this.child});

  @override
  State<TabMotion> createState() => _TabMotionState();
}

class _TabMotionState extends State<TabMotion>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  double _direction = 1;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
      value: 1,
    );
  }

  @override
  void didUpdateWidget(covariant TabMotion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) {
      _direction = widget.index > oldWidget.index ? 1 : -1;
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.value = 1;
      } else {
        _controller.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final progress = Curves.easeOutCubic.transform(_controller.value);
        return Opacity(
          opacity: .65 + .35 * progress,
          child: Transform.translate(
            offset: Offset(12 * _direction * (1 - progress), 0),
            child: child,
          ),
        );
      },
    );
  }
}

class StepsyPageTransitions extends PageTransitionsBuilder {
  const StepsyPageTransitions();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    if (Theme.of(context).platform == TargetPlatform.iOS ||
        Theme.of(context).platform == TargetPlatform.macOS) {
      return CupertinoPageTransition(
        primaryRouteAnimation: animation,
        secondaryRouteAnimation: secondaryAnimation,
        linearTransition: route.popGestureInProgress,
        child: child,
      );
    }
    final eased = animation.drive(CurveTween(curve: Curves.easeOutCubic));
    return FadeTransition(
      opacity: eased,
      child: SlideTransition(
        position: eased.drive(
          Tween(begin: const Offset(.035, 0), end: Offset.zero),
        ),
        child: child,
      ),
    );
  }
}
