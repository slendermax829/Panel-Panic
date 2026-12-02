/// Shared state and rules for the game screens.
///
/// Holds the puzzle state, the flip rule and the callbacks a game screen must
/// implement. Mixed into the game screens such as `RandomGame`,
/// `CustomGame`, or other game modes that may be added in the future.
mixin GameConfig {
  /// Number of panels per side of the square grid.
  late int gridSize;

  /// The layout the player has to reach.
  late List<bool> targetBoard;

  /// The layout the puzzle starts from.
  late List<bool> startingBoard;

  /// Number of moves the player has left.
  late int moves;

  /// Whether the player has reached [targetBoard].
  bool isSolved = false;

  /// Whether the player ran out of moves without solving the puzzle.
  bool isFailed = false;

  /// Panels whose victory animation hasn't finished yet.
  final Set<int> pendingVictoryPanels = {};

  /// Panels whose failure animation hasn't finished yet.
  final Set<int> pendingFailedPanels = {};

  /// Panels that play the failure animation.
  final Set<int> failedPanels = {};

  /// Total number of panels on the grid.
  int get numOfPanels => (gridSize * gridSize);

  /// Flips the panel at [index] and its (up to eight) surrounding panels in
  /// [board], ignoring neighbors that fall outside the grid.
  void applyFlipLogic(List<bool> board, int index){
    final int centerRow = index ~/ gridSize;
    final int centerCol = index % gridSize;

    for(int rowOffset = -1; rowOffset <= 1; rowOffset++){
      for(int colOffset = -1; colOffset <= 1; colOffset++){
        final int targetRow = centerRow + rowOffset;
        final int targetCol = centerCol + colOffset;

        if(targetRow >= 0 && targetRow < gridSize && targetCol >= 0 && targetCol < gridSize){
          final int targetIndex = targetRow * gridSize + targetCol;
          board[targetIndex] = !board[targetIndex];
        }
      }
    }
  }

  /**
   * ---------------------------------------------------------
   * Functions below must be 'overridden' if using this mixin.
   * ---------------------------------------------------------
   */

  /// Sets up a new puzzle and resets the game state.
  void generateNewPuzzle();

  /// Handles the player tapping the panel at [index].
  void onPlayerTap(int index);

  /// Called when the victory animation of the panel at [index] finishes.
  void onVictoryComplete(int index);

  /// Called when the failure animation of the panel at [index] finishes.
  void onFailedComplete(int index);

  /// Restarts the current puzzle from its starting layout.
  void resetPuzzle();

  /// Leaves the game and returns to the title screen.
  void navigateBack();
}