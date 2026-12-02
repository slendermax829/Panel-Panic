
import 'package:flutter/material.dart';
import 'dart:math' as math;

/// Clips its child to a circle centered on [center].
///
/// [fraction] goes from 0 (nothing visible) to 1 (a circle large enough to
/// cover the whole area, however far [center] is from the corners).
class CircleRevealClipper extends CustomClipper<Path> {
  /// The center of the circle, in the clipped area's coordinates.
  final Offset center;

  /// How much of the maximum radius is visible, from 0 to 1.
  final double fraction;

  /// Creates a clipper for a circle at [center] sized by [fraction].
  CircleRevealClipper({required this.center, required this.fraction});

  /// Distance from [center] to the farthest corner of [size].
  static double _calcMaxRadius(Size size, Offset center){
    final width = math.max(center.dx, size.width - center.dx);
    final height = math.max(center.dy, size.height - center.dy);
    return math.sqrt(width * width + height * height);
  }

  @override
  Path getClip(Size size) {
    final double maxRadius = _calcMaxRadius(size, center);
    final double radius = maxRadius * fraction;

    return Path()..addOval(Rect.fromCircle(center: center, radius: radius));
  }

  @override
  bool shouldReclip(covariant CircleRevealClipper oldClipper) {
    return oldClipper.fraction != fraction || oldClipper.center != center;
  }
}

/// A page route that reveals [page] with a growing circle centered on [center].
class CircleRevealPageRoute<T> extends PageRouteBuilder<T> {
  /// The page to show.
  final Widget page;

  /// Where the circle starts growing from.
  final Offset center;

  /// Creates a route that takes [duration] to reveal [page], in both
  /// directions.
  CircleRevealPageRoute({
    required this.page,
    required this.center,
    Duration duration = const Duration(milliseconds: 500),
  }) : super(
        transitionDuration: duration,
        reverseTransitionDuration: duration,
        pageBuilder: (context, animation, secondaryAnimation) => page,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curvedAnimation = CurvedAnimation(
            parent: animation, 
            curve: Curves.easeInOutCubic,
          );

          return ClipPath(
            clipper: CircleRevealClipper(center: center, fraction: curvedAnimation.value),
            child: child,
          );
        },
      );
}

/// Wraps its [child] with a screen transition: a colored circle grows to cover
/// the screen, then shrinks away.
///
/// Place it above the pages that should be covered, and start the transition
/// from a descendant with `CirclePulseTransition.of(context).trigger(...)`.
/// Pointer input is blocked while the circle is showing.
class CirclePulseTransition extends StatefulWidget{
  /// Color of the circle.
  static final Color defaultColor = Colors.white;

  /// The content shown beneath the transition.
  final Widget child;

  /// Creates a transition around [child].
  const CirclePulseTransition({super.key, required this.child});

  /// Returns the state of the closest [CirclePulseTransition] above [context].
  ///
  /// Throws a [FlutterError] if there is none.
  static CirclePulseTransitionState of(BuildContext context) {
    final state = context.findAncestorStateOfType<CirclePulseTransitionState>();
    if (state == null) {
      throw FlutterError('CirclePulseTransition not found above this context.');
    }
    return state;
  }

  @override
  State<StatefulWidget> createState() => CirclePulseTransitionState();
}

/// The state of a [CirclePulseTransition], which runs the animation.
class CirclePulseTransitionState extends State<CirclePulseTransition> with SingleTickerProviderStateMixin{
  /// Runs the 1.5 second animation.
  late final AnimationController _controller;

  /// Size of the circle, from 0 to 1: it grows over the first half of the
  /// animation and shrinks over the second.
  late final Animation<double> _radiusFraction;

  /// Center of the circle, in this widget's coordinates.
  Offset _center = Offset.zero;

  /// Callback to run once, when the circle has fully covered the screen.
  VoidCallback? _onMidPoint;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500)
    )..addListener(_checkMidPoint);

    _radiusFraction = TweenSequence<double>(
      [
        TweenSequenceItem(
          tween: Tween(begin: 0.0, end: 1.0).chain(CurveTween(curve: Curves.easeInCubic)),
          weight: 0.1
        ),

        TweenSequenceItem(
          tween: Tween(begin: 1.0, end: 0.0), 
          weight: 0.1
        )
      ]
    ).animate(_controller);
  }

  /// Runs the pending mid-point callback, once, when the animation reaches its
  /// halfway point.
  void _checkMidPoint() {
    if (_controller.value >= 0.5 && _onMidPoint != null) {
      final callback = _onMidPoint;
      _onMidPoint = null;
      callback!();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Starts the transition.
  ///
  /// The circle grows from [tapPosition] (global coordinates), or from the
  /// center of the screen if omitted. [onMidPoint] runs once, when the circle
  /// covers the screen, which is the moment to swap pages. Does nothing if a
  /// transition is already running.
  void trigger({Offset? tapPosition, VoidCallback? onMidPoint}){
    if (_controller.isAnimating) return;
    final box = context.findRenderObject()! as RenderBox;
    setState(() {
      _center = box.globalToLocal(tapPosition ?? MediaQuery.sizeOf(context).center(Offset.zero));
      _onMidPoint = onMidPoint;
    });
    _controller.forward(from: 0.0);
  }
  
  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        Positioned.fill(child: AnimatedBuilder(
          animation: _radiusFraction,
          builder:(context, _) {
            if (!_controller.isAnimating) return const SizedBox.shrink();
            return AbsorbPointer(
              child: ClipPath(
                clipper: CircleRevealClipper(
                  center: _center, 
                  fraction: _radiusFraction.value
                ),
                child: Container(
                  color: CirclePulseTransition.defaultColor,
                  alignment: Alignment.center,
                ),
              )
            );
          },
        ))
      ],
    );
  }
  
}