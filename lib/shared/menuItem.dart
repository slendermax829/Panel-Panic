import 'package:flutter/material.dart';
/// A widget that is used to act as a menu item.
/// 
/// It scales the [child] widget if user's mouse is hovered over it or not.
class Menuitem extends StatefulWidget {
  /// The child [Widget] to be used to scale when hovered or not.
  final Widget child;

  /// Creates a menu item around [child].
  const new({super.key, required this.child});

  @override
  State<Menuitem> createState() => _MenuitemState();
}

class _MenuitemState extends State<Menuitem> {
  /// Whether the mouse is over the item.
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedScale(
        scale: _isHovered ? 1.1 : 1.0, // scales if mouse is over the region of the attached child widget
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}