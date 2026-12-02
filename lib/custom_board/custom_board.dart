import 'package:flutter/material.dart';
import 'package:panel_puzzle/custom_board/board_creation.dart';
import 'package:panel_puzzle/custom_board/custom_panel.dart';
import 'package:panel_puzzle/sprite/sprite.dart';
import 'package:panel_puzzle/sprite/sprite_animation_controller.dart';
import 'package:panel_puzzle/sprite/sprite_data.dart';

/// The animated board.
///
/// Draws the board sprite with a square grid of [CustomPanel]s on top.
class CustomBoard extends StatefulWidget {
  /// Name of the sprite atlas used for the board frame.
  final _filename = 'Board';

  /// Number of panels per side of the grid.
  final int boardSize;

  /// Panel states (`true` is flipped).
  final List<bool> panels;

  /// Called with the index of a tapped panel. Panels ignore taps if `null`.
  final ValueChanged<int>? onPanelTap;

  /// The editing mode, which sets the hover border color.
  final BoardMode mode;

  /// Index of the panel that can't be tapped in [BoardMode.Puzzle], shown with
  /// the "wrong panel" frame, or `null` for none.
  final int? blockedPanel;

  /// Creates a board with [boardSize] x [boardSize] panels taken from [panels].
  CustomBoard({
    super.key,
    required this.boardSize,
    required this.panels,
    required this.mode,
    this.onPanelTap,
    this.blockedPanel,
  });

  @override
  State<CustomBoard> createState() => _CustomBoardState();
}

class _CustomBoardState extends State<CustomBoard> with SingleTickerProviderStateMixin {
  /// The Custom Board's dedicated animation controller
  SpriteAnimationController? _boardController;

  /// Index of the panel under the mouse, `-1` if none has been hovered.
  int _hoveredPanelIndex = -1;

  @override
  void initState() {
    super.initState();
    _setup();
  }

  @override
  void dispose() {
    _boardController?.dispose();
    super.dispose();
  }

  /// Loads the board atlas and starts the looping `board` animation.
  void _setup() async {
    final atlas = await SpriteDataCollection.acquireData(widget._filename);
    if (!mounted) return;

    final controller = SpriteAnimationController(atlas: atlas, vsync: this);

    try {
      controller.play('board', loop: true, fps: 24); // plays the animation
    } catch (_) {
      controller.dispose();
    }

    setState(() => _boardController = controller);
  }

  @override
  Widget build(BuildContext context) {
    final controller = _boardController;

    return Stack(
      children: [
        controller == null
            ? const SizedBox.shrink()
            : AspectRatio(
                aspectRatio: 1,
                child: AnimatedSprite(controller: controller),
              ),
        Padding(
          padding: const EdgeInsets.all(40.0),
          child: AspectRatio(
            aspectRatio: 1,
            child: GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              itemCount: widget.panels.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: widget.boardSize,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
              ),
              itemBuilder: (context, index) {
                final bool flippedPanel = widget.panels[index];

                return MouseRegion(
                  cursor: SystemMouseCursors.click,
                  onHover: (event) =>
                      setState(() => _hoveredPanelIndex = index),
                  child: Container(
                    decoration: BoxDecoration(
                      border: widget.mode == .Design
                          ? _hoveredPanelIndex != index
                                ? null
                                : Border.all(color: Colors.lightGreen)
                          : _hoveredPanelIndex != index
                          ? null
                          : Border.all(color: Colors.yellowAccent),
                    ),
                    child: GestureDetector(
                      onTap: widget.onPanelTap != null
                          ? () => widget.onPanelTap!(index)
                          : null,
                      child: CustomPanel(
                        isFlipped: flippedPanel,
                        isBlocked:
                            widget.mode == .Puzzle &&
                            widget.blockedPanel == index,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
