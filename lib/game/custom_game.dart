import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:panel_puzzle/custom_board/board_entry.dart';
import 'package:panel_puzzle/game/board.dart';
import 'package:panel_puzzle/game/game_config.dart';
import 'package:panel_puzzle/game/titleScreen.dart';
import 'package:panel_puzzle/shared/GameTransition.dart';
import 'package:pixelarticons/pixel.dart';

class CustomGame extends StatefulWidget {
  static final _maxTime = Duration(hours: 99, minutes: 99, seconds: 99).inMilliseconds;

  final BoardEntry board;

  const CustomGame({super.key, required this.board});

  @override
  State<CustomGame> createState() => _CustomGameState();
}

class _CustomGameState extends State<CustomGame> with GameConfig{
  final Stopwatch _stopwatch = Stopwatch();
  Timer? _timer;
  Duration? _bestTime;

  late List<bool> _playerBoard;


  bool get _validBoard =>
      gridSize > 0 &&
      startingBoard.length == numOfPanels &&
      targetBoard.length == startingBoard.length &&
      (moves > 0 || listEquals(startingBoard, targetBoard));

  int get _numOfPanels => (widget.board.gridSize! * widget.board.gridSize!);

  @override
  void initState() {
    super.initState();
    generateNewPuzzle();
    _startTimer();
    if (_validBoard) _startAttempt();
  }

  @override
  void generateNewPuzzle() {
    setState((){
      gridSize = widget.board.gridSize ?? 3;
      startingBoard = List.of(widget.board.startBoard ?? []);
      targetBoard = List.of(widget.board.endBoard ?? []);
      _playerBoard = List.of(startingBoard);
      _bestTime = widget.board.clearTime;
      moves = widget.board.steps!.length;
      _startTimer();
      if(_validBoard) _startAttempt();
    });
  }


  void _startTimer() {
    _timer?.cancel();
    _stopwatch
      ..reset()
      ..start();
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (mounted) setState(() {});
    });
  }

  void _startAttempt() {
    if (listEquals(_playerBoard, targetBoard)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !isSolved && listEquals(_playerBoard, targetBoard)) {
          _finishAttempt();
        }
      });
    }
  }
  @override
  void resetPuzzle() {
    setState(() {
      moves = widget.board.steps!.length;
      _playerBoard = List.of(startingBoard);
      isSolved = false;
      isFailed = false;
      pendingVictoryPanels.clear();
      pendingFailedPanels.clear();
      failedPanels.clear();
      _startAttempt();
    });
  }

  @override
  void onPlayerTap(int index) {
    if (isSolved || isFailed || moves <= 0) return;
    setState(() {
      applyFlipLogic(_playerBoard, index);
      moves--;
      isSolved = listEquals(_playerBoard, targetBoard);

      if(isSolved){
        _stopwatch.stop();
        _timer?.cancel();
        pendingVictoryPanels
          ..clear()
          ..addAll(List.generate(_numOfPanels, (index) => index));
      }else if (moves == 0){
        isFailed = true;
        failedPanels
          ..clear()
          ..addAll(
            List.generate(_numOfPanels, (index) => index).where(
              (index) => _playerBoard[index] != targetBoard[index],
            ),
          );
        
        pendingFailedPanels
          ..clear()
          ..addAll(failedPanels);
      }   
    });
  }

  @override
  void navigateBack() async {
    final confirm = isSolved 
      ? true 
      : await showDialog<bool>(
            barrierDismissible: false,
            context: context,
            builder: (context) => AlertDialog(
              title: const Center(child: Text('Leave current game?')),
              content: const Column(
                mainAxisAlignment: .center,
                mainAxisSize: .min,
                children: [
                  Text('Are you sure you want to leave this puzzle?'),
                  Text('Your time will not be saved.')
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
        onMidPoint: () {
          navigator.push(PageRouteBuilder<void>(
            transitionDuration: Duration.zero,
            reverseTransitionDuration: Duration.zero,
            pageBuilder: (context, animation, secondaryAnimation) => TitleScreen(),
          ));
        },
      );
    }
  }

  Future<void> _finishAttempt() async {
    _stopwatch.stop();
    _timer?.cancel();
    final time = _stopwatch.elapsed;
    setState(() => isSolved = true);

    String? saveError;
    try {
      _bestTime = await BoardJsonWriter.recordClearTime(widget.board, time);
    } catch (error) {
      saveError = 'Could not save your best time: $error';
    }
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Center(child: Text('Congratulations!')),
        content: Column(
          mainAxisAlignment: .center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Time: ${BoardEntry.formatTime(time)}'),
            Text('Best: ${_bestTime == null ? 'Not set' : BoardEntry.formatTime(_bestTime!)}'),
            if(_bestTime == null || time.inMilliseconds <= _bestTime!.inMilliseconds)
              ...[
                const Divider(thickness: 1.25,), 
                const Text(
                  'New High Score!', 
                  style: TextStyle(
                    color: Colors.green, 
                    fontSize: 25, 
                    decoration: .underline,
                    decorationColor: Colors.green
                  ),
                ),
              ],
            if (saveError != null) Text(saveError),
          ],
        ),
        actionsAlignment: .center,
        actions: [
          FilledButton(
            onPressed: () {
              Navigator.of(context).pop();
              navigateBack();
            },
            child: const Text('Back to menu'),
          ),
        ],
      ),
    );
  }

  @override
  void onVictoryComplete(int index) {
    if (!mounted || !isSolved || !pendingVictoryPanels.remove(index)) return;
    if (pendingVictoryPanels.isEmpty) _finishAttempt();
  }

  @override
  void onFailedComplete(int index){
    if (!mounted || !isFailed || !pendingFailedPanels.remove(index)) return;
    if (pendingFailedPanels.isEmpty) {
      resetPuzzle();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _stopwatch.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: IconButton(
          tooltip: 'Back to Title Screen',
          onPressed: () => navigateBack(), 
          icon: Icon(Icons.arrow_back_ios)
        ),
        title: Text(
          widget.board.name ?? 'Custom Game',
          style: TextStyle(fontSize: 36),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Restart Puzzle',
            onPressed: isSolved ? null : resetPuzzle, 
            icon: Icon(Pixel.reload)
          )
        ],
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
                                    '$moves',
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
                                  boardSize: gridSize,
                                  panels: targetBoard,
                                  isInteractive: false,
                                  isVictory: isSolved,
                                  failedPanels: failedPanels,
                                  onVictoryComplete: onVictoryComplete,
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
                                    'TIME',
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
                                  BoardEntry.formatTime(_stopwatch.elapsed),
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 25,
                                    letterSpacing: 6,
                                    color: _stopwatch.elapsed.inMilliseconds < (_bestTime?.inMilliseconds ?? CustomGame._maxTime)
                                      ? Colors.greenAccent 
                                      : Colors.redAccent,
                                  ),
                                ),
                                const FittedBox(
                                  child: Text(
                                    'BEST',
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
                                  _bestTime == null ? '99:99:99' : BoardEntry.formatTime(_bestTime!),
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
                      child: Center(
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: Board(
                            boardSize: gridSize,
                            panels: _playerBoard,
                            isInteractive: !isSolved && !isFailed,
                            onPanelTap: onPlayerTap,
                            isVictory: isSolved,
                            failedPanels: failedPanels,
                            onVictoryComplete: onVictoryComplete,
                            onFailedComplete: onFailedComplete,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
