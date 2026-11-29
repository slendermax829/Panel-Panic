import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:panel_puzzle/game/board.dart';
import 'package:panel_puzzle/game/titleScreen.dart';
import 'package:panel_puzzle/shared/GameTransition.dart';
import 'package:panel_puzzle/shared/highscore.dart';

class RandomGame extends StatefulWidget {
  static final Random _rand = Random();

  static int gridSize = 4;
  static int _scrambledMoves = 1;

  static const int _tries = 3;

  static int scoreStreak = 0;

  static void setScrambledMoves(){
    _scrambledMoves = _rand.nextInt(3) + 1;
  }

  static void _setBoardSize(){
    if(scoreStreak % 5 == 0){
      gridSize++;
    }
  }

  const RandomGame({super.key});

  @override
  State<RandomGame> createState() => _RandomGameState();
}

class _RandomGameState extends State<RandomGame> {
  late List<bool> _initialTargetBoard;
  late List<bool> _initialPlayerBoard;

  late List<bool> _targetBoard;
  late List<bool> _playerBoard;

  late int _moves;
  late int _tries;

  bool _isSolved = false;
  bool _isFailed = false;

  final Set<int> _pendingVictoryPanels = {};
  final Set<int> _pendingFailedPanels = {};
  final Set<int> _failedPanels = {};

  int get _numOfPanels => (RandomGame.gridSize * RandomGame.gridSize);

  @override
  void initState() {
    _moves = RandomGame._scrambledMoves;
    _tries = RandomGame._tries;
    _generateNewPuzzle();

    super.initState();
  }

  void _navigateBack() async {
    final bool? confirm = await showDialog<bool>(
            barrierDismissible: false,
            context: context,
            builder: (context) => AlertDialog(
              title: const Center(child: Text('Leave current game?')),
              content: Column(
                mainAxisAlignment: .center,
                mainAxisSize: .min,
                children: [
                  const Text('Are you sure you want to leave this game?'),
                  const Text('Your current streak will not be saved'),
                ],
              ),
              actionsAlignment: .center,
              actions: [
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: Colors.red),
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('Confirm'),
                ),
              ],
            ),
          );
      
    if(confirm! && mounted){
      final navigator = Navigator.of(context);
    
      CirclePulseTransition.of(context).trigger(
        MediaQuery.sizeOf(context).center(Offset.zero),
        onMidPoint: () {
          navigator.push(PageRouteBuilder<void>(
            transitionDuration: Duration.zero,
            reverseTransitionDuration: Duration.zero,
            pageBuilder: (context, animation, secondaryAnimation) => Titlescreen(),
          ));
        },
      );
    }
  }
  
  void _generateNewPuzzle(){
    final Random rand = Random();
    final List<bool> startingBoard = List.generate(_numOfPanels, (_) => rand.nextBool());

    setState(() {
      _playerBoard = List.from(startingBoard);
      _targetBoard = _setBoardIndices(List.from(startingBoard));
      _initialPlayerBoard = List.from(_playerBoard);
      _initialTargetBoard = List.from(_targetBoard);
      _moves = RandomGame._scrambledMoves;
      _tries = RandomGame._tries;
      _isSolved = false;
      _isFailed = false;
      _pendingVictoryPanels.clear();
      _pendingFailedPanels.clear();
      _failedPanels.clear();
    });
  }

  List<bool> _setBoardIndices(List<bool> board){
    final Random rand = Random();
    final Set<int> chosenIndices = {};

    while(chosenIndices.length < RandomGame._scrambledMoves){
      chosenIndices.add(rand.nextInt(_numOfPanels));
    }

    for(final int index in chosenIndices){
      _applyFlipLogic(board, index);
    }

    return board;
  }

  void _applyFlipLogic(List<bool> board, int index){
    final int centerRow = index ~/ RandomGame.gridSize;
    final int centerCol = index % RandomGame.gridSize;

    for(int rowOffset = -1; rowOffset <= 1; rowOffset++){
      for(int colOffset = -1; colOffset <= 1; colOffset++){
        final int targetRow = centerRow + rowOffset;
        final int targetCol = centerCol + colOffset;

        if(targetRow >= 0 && targetRow < RandomGame.gridSize && targetCol >= 0 && targetCol < RandomGame.gridSize){
          final int targetIndex = targetRow * RandomGame.gridSize + targetCol;
          board[targetIndex] = !board[targetIndex];
        }
      }
    }
  }

  void _onPlayerTap(int index){
    // Can only tap if game isn't solved and player has moves left and tries left
    if(_isSolved || _moves <= 0 || _tries <= 0) return;

    setState((){
      _applyFlipLogic(_playerBoard, index);
      _moves--;
      _isSolved = listEquals(_playerBoard, _targetBoard);

      if (_isSolved) {
        _pendingVictoryPanels
          ..clear()
          ..addAll(List.generate(_numOfPanels, (index) => index));

      } else if (_moves == 0) {
        _tries--;
        _isFailed = true;
        _failedPanels
          ..clear()
          ..addAll(
            List.generate(_numOfPanels, (index) => index).where(
              (index) => _tries == 0 || _playerBoard[index] != _targetBoard[index],
            ),
          );

        _pendingFailedPanels
          ..clear()
          ..addAll(_failedPanels);
      }
    });
  }

  void _onVictoryComplete(int index) {
    if (!mounted || !_isSolved || !_pendingVictoryPanels.remove(index)) return;
    if (_pendingVictoryPanels.isEmpty) _showWinDialog();
  }

  void _onFailedComplete(int index){
    if (!mounted || !_isFailed || !_pendingFailedPanels.remove(index)) return;
    if (_pendingFailedPanels.isEmpty) {
      if (_tries == 0) {
        _showGameOverDialog();
      } else {
        _tryAgainDialog();
      }
    }
  }

  void _showWinDialog(){
      showDialog(
        context: context, 
        barrierDismissible: false,
        builder:(context) => AlertDialog(
          title: const Text('Congratulations!'),
          content: Column(
            mainAxisAlignment: .center,
            mainAxisSize: .min,
            children: [
              const Text('You solved the puzzle'),
              Text('Your current streak: ${RandomGame.scoreStreak+1}')
            ],
          ),
          actions: [
            FilledButton(
              onPressed:() {
                final navigator = Navigator.of(context);
    
                CirclePulseTransition.of(context).trigger(
                  MediaQuery.sizeOf(context).center(Offset.zero),
                  onMidPoint: () {
                    RandomGame.setScrambledMoves();
                    RandomGame._setBoardSize();
                    _generateNewPuzzle();
                    navigator.pop(PageRouteBuilder<void>(
                      transitionDuration: Duration.zero,
                      reverseTransitionDuration: Duration.zero,
                      pageBuilder: (context, animation, secondaryAnimation) => RandomGame(),
                    ));
                  },
                );
                RandomGame.scoreStreak++;
              },
              child: const Text('Next')
            )
          ],
        ),
    );
  }

  void _tryAgainDialog(){
    showDialog(
      context: context, 
      barrierDismissible: false,
      builder:(context) => AlertDialog(
        title: const Center(child: Text('Try Again')),
        content: Column(
          mainAxisAlignment: .center,
          mainAxisSize: .min,
          children: [
            const Text('You ran out of moves.'),
            Text('Tries left $_tries')
          ],
        ),
        actionsAlignment: .center,
        actions: [
          FilledButton(
            onPressed:() {
              Navigator.of(context).pop();
              _resetCurrentPuzzle();
            },
            child: const Text('Confirm')
          )
        ],
      ),
    );
  }

  void _showGameOverDialog() async{
    final savedScore = await StreakHighScore.getHighScore();

    if(RandomGame.scoreStreak > savedScore){
      await StreakHighScore.saveHighScore(RandomGame.scoreStreak);
    }

    showDialog(
      context: context, 
      barrierDismissible: false,
      builder:(context) => AlertDialog(
        title: const Text('Game Over!', textAlign: TextAlign.center,),
        content: Column(
          mainAxisAlignment: .center,
          mainAxisSize: .min,
          children: [
            Text('You ran out of tries!'),
            if (RandomGame.scoreStreak > savedScore)
              ...[
                const Divider(thickness: 1.25,),
                Text(
                  'New HighScore: ${RandomGame.scoreStreak}',
                  style: TextStyle(
                    color: Colors.green,
                    fontSize: 25,
                    decoration: .underline,
                    decorationColor: Colors.green
                  ),
                )
              ]
          ],
        ),
        actionsAlignment: .center,
        actions: [
          FilledButton(
            onPressed:() {
              final navigator = Navigator.of(context);
                CirclePulseTransition.of(context).trigger(
                  MediaQuery.sizeOf(context).center(Offset.zero),
                  onMidPoint: () {
                    navigator.pop(); // to get out of dialog box
                    navigator.pop();
                  },
                );
            },
            child: const Text('Confirm')
          )
        ],
      ),
    );
  }

  void _resetCurrentPuzzle(){
    setState((){
      _playerBoard = List.from(_initialPlayerBoard);
      _targetBoard = List.from(_initialTargetBoard);
      _moves = RandomGame._scrambledMoves;
      _isSolved = false;
      _isFailed = false;
      _pendingFailedPanels.clear();
      _failedPanels.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios),
          tooltip: 'Back to menu',
          onPressed: () => _navigateBack(),
        ),
        title: const Text('Random Game', style: TextStyle(fontFamily: 'GameFonts', fontSize: 36),),
        titleTextStyle: TextStyle(
          fontSize: 20,
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          child: Column(
            mainAxisAlignment: .spaceEvenly,
            children: [
              const Text(
                'TARGET',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 25,
                  letterSpacing: 6,
                  color: Colors.yellowAccent,
                  decoration: TextDecoration.underline,
                  decorationColor: Colors.yellowAccent
                ),
              ),
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: .min,
                        spacing: 10,
                        children: [
                          const FittedBox(
                            child: Text(
                              'TRIES',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 25,
                                letterSpacing: 6,
                                color: Colors.yellowAccent,
                                decoration: TextDecoration.underline,
                                decorationColor: Colors.yellowAccent
                              ),
                            ),
                          ),
                          ...List.generate(RandomGame._tries, (index){
                            final isTry = index < _tries;
                            return Semantics(
                              child: Container(
                                width: 15,
                                height: 15,
                                margin: const EdgeInsets.symmetric(vertical: 3),
                                decoration: BoxDecoration(
                                  color: isTry ? Colors.green : Colors.red.shade800,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.yellowAccent)
                                ),
                              ),
                            );
                          })
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Center(
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: Board(
                            boardSize: RandomGame.gridSize,
                            panels: _targetBoard,
                            isInteractive: false,
                            isVictory: _isSolved,
                            failedPanels: _failedPanels,
                            onFailedComplete: _onFailedComplete,
                            onVictoryComplete: _onVictoryComplete,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        mainAxisSize: .min,
                        children: [
                          const FittedBox(
                            child: Text(
                              'STREAK',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 25,
                                letterSpacing: 6,
                                color: Colors.yellowAccent,
                                decoration: TextDecoration.underline,
                                decorationColor: Colors.yellowAccent
                              ),
                            ),
                          ),
                          Text(
                            '${RandomGame.scoreStreak}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 25,
                              letterSpacing: 6,
                              color: Colors.yellowAccent,
                            ),
                          )
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 15, thickness: 3, indent: 50, endIndent: 50,),
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: .min,
                        spacing: 10,
                        children: [
                          const FittedBox(
                            child: Text(
                              'MOVES',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 25,
                                letterSpacing: 6,
                                color: Colors.yellowAccent,
                                decoration: TextDecoration.underline,
                                decorationColor: Colors.yellowAccent
                              ),
                            ),
                          ),
                          FittedBox(
                            child: Text(
                              '$_moves',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 25,
                                letterSpacing: 6,
                                color: Colors.yellowAccent,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Center(
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: Board(
                            boardSize: RandomGame.gridSize,
                            panels: _playerBoard,
                            isInteractive: true,
                            onPanelTap: _onPlayerTap,
                            isVictory: _isSolved,
                            failedPanels: _failedPanels,
                            onVictoryComplete: _onVictoryComplete,
                            onFailedComplete: _onFailedComplete,
                          ),
                        ),
                      ),
                    ),
                    const Expanded(child: SizedBox.shrink()), // mirrors the target row's right column so the board stays centered
                  ],
                ),
              )
            ],
          ),
        )
      ),
    );
  }
}