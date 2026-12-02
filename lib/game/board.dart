import 'package:flutter/material.dart';
import 'package:panel_puzzle/game/panel.dart';
import 'package:panel_puzzle/sprite/sprite.dart';
import 'package:panel_puzzle/sprite/sprite_animation_controller.dart';
import 'package:panel_puzzle/sprite/sprite_data.dart';

/// The animated game board.
///
/// Draws the board sprite with a square grid of [Panel]s on top, and forwards
/// taps and the panels' victory and failure animation callbacks.
class Board extends StatefulWidget {
  /// Name of the sprite atlas used for the board frame.
  final _filename = 'Board';

  /// Number of panels per side of the grid.
  final int boardSize;

  /// Panel states (`true` is flipped), in row-major order.
  final List<bool> panels;

  /// Whether panels react to hover and taps.
  final bool isInteractive;

  /// Called with the index of a tapped panel, if [isInteractive].
  final ValueChanged<int>? onPanelTap;

  /// Whether every panel plays the victory animation.
  final bool isVictory;

  /// Indices of the panels that play their failure animation.
  final Set<int> failedPanels;

  /// Called with a panel's index when its victory animation finishes.
  final ValueChanged<int>? onVictoryComplete;

  /// Called with a panel's index when its failure animation finishes.
  final ValueChanged<int>? onFailedComplete;

  /// Creates a board with [boardSize] x [boardSize] panels taken from [panels].
  Board({
    super.key,
    required this.boardSize,
    required this.panels,
    required this.isInteractive,
    this.onPanelTap,
    this.isVictory = false,
    this.failedPanels = const {},
    this.onVictoryComplete,
    this.onFailedComplete,
  });

  @override
  State<Board> createState() => _BoardState();
}

class _BoardState extends State<Board> with SingleTickerProviderStateMixin {
  /// [Board]'s dedicated animation controller
  SpriteAnimationController? _boardController;

  /// Index of the panel under the mouse, or `-1` if none has been hovered.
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
      controller.play('board', loop: true, fps: 24);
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
          padding: const EdgeInsets.all(25.0),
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
                  cursor: widget.isInteractive
                      ? SystemMouseCursors.click
                      : MouseCursor.defer,
                  onHover: (event) {
                    if (widget.isInteractive) {
                      setState(() => _hoveredPanelIndex = index);
                    }
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      border: _hoveredPanelIndex != index
                          ? null
                          : BoxBorder.all(color: Colors.orangeAccent),
                    ),
                    child: GestureDetector(
                      onTap: widget.isInteractive && widget.onPanelTap != null
                          ? () => widget.onPanelTap!(index)
                          : null,
                      child: Panel.game(
                        isFlipped: flippedPanel,
                        isVictory: widget.isVictory,
                        isFailed: widget.failedPanels.contains(index),
                        onVictoryComplete: widget.onVictoryComplete == null
                            ? null
                            : () => widget.onVictoryComplete!(index),
                        onFailedComplete: widget.onFailedComplete == null
                            ? null
                            : () => widget.onFailedComplete!(index),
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
