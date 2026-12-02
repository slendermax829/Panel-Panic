mixin GameConfig {
  late int gridSize;

  late List<bool> targetBoard;
  late List<bool> startingBoard;

  late int moves;

  bool isSolved = false;
  bool isFailed = false;

  final Set<int> pendingVictoryPanels = {};
  final Set<int> pendingFailedPanels = {};
  final Set<int> failedPanels = {};

  int get numOfPanels => (gridSize * gridSize);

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

  void generateNewPuzzle();

  void onPlayerTap(int index);

  void onVictoryComplete(int index);
  void onFailedComplete(int index);

  void resetPuzzle();

  void navigateBack();
}