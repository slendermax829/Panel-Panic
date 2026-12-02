import 'package:flutter/material.dart';

/// A full-screen decorative backdrop shared across screens.
///
/// Paints `assets/images/background.png` to fill the available space, with a
/// pillar image (`assets/images/pillar.png`) on each side. The right pillar is
/// mirrored horizontally.
class Background extends StatelessWidget {
  /// Images used by this widget, Keys are represented by their respective names, (`background` and `pillar`).
  static final Map<String,Image> _images = {
    'background': Image.asset('assets/images/background.png', fit: BoxFit.cover,),
    'pillar' : Image.asset('assets/images/pillar.png', fit: BoxFit.cover,)
  };

  /// Creates a [Background].
  const new({super.key});

  /// Builds the backdrop: the background image with a mirrored pair of pillars
  /// laid out on its left and right edges.
  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: _images['background']!,
        ),
        Row(
          mainAxisAlignment: .spaceBetween,
          crossAxisAlignment: .stretch,
          children: [
            Flexible(
              flex: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 400,
                ),
                child: _images['pillar'],
              ),
            ),
            Flexible( // this is the right side pillar
              flex: 1,
              child: Transform.flip(
                flipX: true,
                flipY: false,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 400
                  ),
                  child: _images['pillar'],
                ),
              ),
            )
          ],
        )
      ],
    );
  }
}