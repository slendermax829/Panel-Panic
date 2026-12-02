import 'package:flutter/material.dart';
import 'package:panel_puzzle/custom_board/board_creation.dart';
import 'package:panel_puzzle/custom_board/board_entry.dart';
import 'package:panel_puzzle/game/custom_game.dart';
import 'package:panel_puzzle/game/random_game.dart';
import 'package:panel_puzzle/shared/transition.dart';
import 'package:panel_puzzle/shared/highscore.dart';
import 'package:panel_puzzle/shared/menuItem.dart';
import 'package:pixelarticons/pixel.dart';

/// The main menu.
///
/// Shows the streak high score and the entries for the random game, custom
/// games and board creation, plus a button that erases all saved data.
class TitleScreen extends StatefulWidget {
  /// Creates the title screen.
  const TitleScreen({super.key});

  @override
  State<TitleScreen> createState() => _TitleScreenState();
}

class _TitleScreenState extends State<TitleScreen> {
  /// Scale factor for the title image.
  static const double _titleScale = 0.6;

  /// Scale factor for the menu item images.
  static const double _menuScale = 0.05;

  /// The saved streak high score.
  late Future<int> _highScoreFuture = StreakHighScore.getHighScore();

  /// Whether any saved data exists, which enables the erase button.
  late Future<bool> _hasDataFuture = _hasData();

  /// Whether there is a streak high score or at least one saved board.
  Future<bool> _hasData() async {
    final hasStreak = await _highScoreFuture > 0;
    final hasBoards = !await BoardJsonWriter.isEmpty;

    return hasStreak || hasBoards;
  }

  /// After confirmation, erases the high score and every saved board, then reloads the title screen.
  void _resetAll() async {
    final confirm = await showDialog<bool>(
      barrierDismissible: false,
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Center(child: Text('Delete Everything?')),
          content: Column(
            mainAxisAlignment: .center,
            mainAxisSize: .min,
            children: [
              const Text('Are you sure you want to delete everything?'),
              const Text(
                'WARNING: If confirmed, the current data will be lost forever!',
              ),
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
        );
      },
    );

    if (confirm! && mounted) {
      final navigator = Navigator.of(context);

      CirclePulseTransition.of(context).trigger(
        onMidPoint: () async {
          await StreakHighScore.resetHighScore();
          await BoardJsonWriter.clear();
          await navigator.pushReplacement(
            PageRouteBuilder<void>(
              transitionDuration: Duration.zero,
              reverseTransitionDuration: Duration.zero,
              pageBuilder: (context, animation, secondaryAnimation) =>
                  TitleScreen(),
            ),
          );
        },
      );
    }
  }

  /// Navigates to new [screen] with a transition starting at from child widget's [position].
  void _navigateToScreen(
    BuildContext context,
    Offset position,
    Widget screen,
  ) async {
    final navigator = Navigator.of(context);

    CirclePulseTransition.of(context).trigger(
      tapPosition: position,
      onMidPoint: () async {
        await navigator.push(
          PageRouteBuilder<void>(
            transitionDuration: Duration.zero,
            reverseTransitionDuration: Duration.zero,
            pageBuilder: (context, animation, secondaryAnimation) => screen,
          ),
        );
        // Reload the high score after returning from a random game
        if (mounted) {
          _highScoreFuture = StreakHighScore.getHighScore();
          _hasDataFuture = _hasData();
          setState(() {});
        }
      },
    );
  }

  /// Shows a dialog listing the saved boards.
  ///
  /// Returns the board the player picks, or `null` if the dialog is dismissed.
  Future<BoardEntry?> _viewBoards() async {
    final boardsFuture = BoardJsonWriter.readAll();
    return await showGeneralDialog<BoardEntry>(
      barrierDismissible: true,
      barrierLabel: 'Dismiss',
      context: context,
      transitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (context, animation, secondaryAnimation) {
        return SafeArea(
          child: Align(
            alignment: .center,
            widthFactor: 200,
            heightFactor: 100,
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Material(
                borderRadius: BorderRadius.circular(12),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 525,
                    maxHeight: 600,
                  ),
                  child: FutureBuilder<List<BoardEntry>>(
                    future: boardsFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Center(child: CircularProgressIndicator());
                      }

                      if (snapshot.hasError) {
                        return Center(
                          child: Text(
                            'Could not load boards: ${snapshot.error}',
                          ),
                        );
                      }
                      final boards = snapshot.data ?? [];
                      debugPrint('\nLength of Boards: ${boards.length}');

                      if (boards.isEmpty) {
                        return Padding(
                          padding: const EdgeInsets.all(30.0),
                          child: Column(
                            mainAxisSize: .min,
                            children: [
                              const Text(
                                'No boards found!',
                                style: TextStyle(
                                  fontSize: 25,
                                  letterSpacing: 5,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                              const Text(
                                'Try creating a board from \'Board Creation\'',
                                style: TextStyle(fontSize: 20),
                              ),
                            ],
                          ),
                        );
                      }

                      return Column(
                        mainAxisAlignment: .spaceBetween,
                        mainAxisSize: .min,
                        crossAxisAlignment: .center,
                        spacing: 15,
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(8),
                            child: Text(
                              'Your Boards (${boards.length})',
                              style: TextStyle(
                                fontSize: 40,
                                decoration: .underline,
                                letterSpacing: 15,
                              ),
                            ),
                          ),
                          const Text(
                            'Please select a board below',
                            style: TextStyle(fontSize: 20),
                          ),
                          Flexible(
                            flex: 5,
                            child: Container(
                              color: Colors.blueGrey.shade100,
                              padding: EdgeInsetsGeometry.all(25),
                              alignment: .centerStart,
                              child: ListView.builder(
                                padding: EdgeInsets.symmetric(vertical: 30),
                                itemCount: boards.length,
                                itemBuilder: (context, index) {
                                  final board = boards[index];
                                  return Card(
                                    child: ListTile(
                                      textColor: Colors.white,
                                      leading: const Icon(
                                        Pixel.grid2x22,
                                        color: Colors.white,
                                      ),
                                      title: Text(board.name ?? 'Unknown'),
                                      subtitle: Text(
                                        'Author: ${board.authorName ?? 'UNKNOWN'}, Date: ${board.dateFormat}',
                                      ),
                                      trailing: Text(
                                        'Clear Time: ${board.clearTimeFormat}',
                                      ),
                                      onTap: () =>
                                          Navigator.of(context).pop(board),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        );
      },
      barrierColor: Colors.black54,
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.95, end: 1.0).animate(
              CurvedAnimation(parent: animation, curve: Curves.easeOut),
            ),
            alignment: Alignment.center,
            child: child,
          ),
        );
      },
    );
  }

  /// Asks whether to create a new board or edit an existing one.
  Future<void> _openBoardCreation(Offset position) async {
    final boardType = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        contentPadding: EdgeInsetsGeometry.symmetric(
          vertical: 30,
          horizontal: 20,
        ),
        title: const Center(
          child: Text('Which type of board do you wish to create?'),
        ),
        alignment: .center,
        children: [
          FilledButton(
            style: FilledButton.styleFrom(
              side: BorderSide(color: Colors.yellowAccent),
            ),
            onPressed: () => Navigator.of(context).pop('edit'),
            child: const Text('Edit an Existing Board'),
          ),
          SizedBox(height: 10),
          FilledButton(
            style: FilledButton.styleFrom(
              side: BorderSide(color: Colors.yellowAccent),
            ),
            onPressed: () => Navigator.of(context).pop('new'),
            child: const Text('Create a New Board'),
          ),
        ],
      ),
    );

    if (!mounted || boardType == null) return;

    switch (boardType) {
      case 'new':
        _navigateToScreen(context, position, BoardCreationMode());
      case 'edit':
        final board = await _viewBoards();

        if (!mounted || board == null) return;
        _navigateToScreen(
          context,
          position,
          BoardCreationMode(entryId: board.id),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leadingWidth: 400,
        leading: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15),
          child: FutureBuilder<int>(
            future: _highScoreFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.done &&
                  snapshot.hasData) {
                return Text(
                  'Streak HighScore: ${snapshot.data}',
                  style: TextStyle(fontSize: 30),
                );
              } else {
                return Text('Streak HighScore: ERROR');
              }
            },
          ),
        ),
        actionsPadding: EdgeInsets.symmetric(horizontal: 15),
        actions: [
          FutureBuilder<bool>(
            future: _hasDataFuture,
            builder: (BuildContext context, AsyncSnapshot<bool> snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return CircularProgressIndicator();
              }
              return IconButton(
                tooltip: snapshot.hasData ? 'Erase Data' : null,
                onPressed: (snapshot.data ?? false) ? _resetAll : null,
                icon: Icon(Pixel.trashsharp),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.all(10),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: constraints.maxHeight > 20
                    ? constraints.maxHeight - 20
                    : 0,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: 5,
                    children: [
                      Image.asset(
                        'assets/images/title.png',
                        scale: _titleScale,
                        fit: BoxFit.contain,
                      ),
                      const SizedBox(height: 50),
                      Menuitem(
                        child: Builder(
                          builder: (context) {
                            return InkWell(
                              hoverColor: Colors.transparent,
                              splashColor: Colors.transparent,
                              onTap: () {
                                RandomGame.resetRandomGame();
                                RandomGame.setScrambledMoves();

                                final box =
                                    context.findRenderObject()! as RenderBox;
                                final position = box.localToGlobal(
                                  box.size.center(Offset.zero),
                                ); // gets the card's middle position to render the transition
                                _navigateToScreen(
                                  context,
                                  position,
                                  const RandomGame(),
                                );
                              },
                              child: Image.asset(
                                'assets/images/random game.png',
                                scale: _menuScale,
                                fit: .contain,
                              ),
                            );
                          },
                        ),
                      ),
                      Menuitem(
                        child: Builder(
                          builder: (context) {
                            return InkWell(
                              hoverColor: Colors.transparent,
                              onTap: () async {
                                final box =
                                    context.findRenderObject()! as RenderBox;
                                final position = box.localToGlobal(
                                  box.size.center(Offset.zero),
                                ); // gets the card's middle position to render the transition
                                final board = await _viewBoards();
                                if (!mounted || board == null) return;
                                _navigateToScreen(
                                  this.context,
                                  position,
                                  CustomGame(board: board),
                                );
                              },
                              child: Image.asset(
                                'assets/images/custom game.png',
                                scale: _menuScale,
                                fit: .contain,
                              ),
                            );
                          },
                        ),
                      ),
                      Menuitem(
                        child: Builder(
                          builder: (context) {
                            return InkWell(
                              hoverColor: Colors.transparent,
                              onTap: () {
                                final box =
                                    context.findRenderObject()! as RenderBox;
                                final position = box.localToGlobal(
                                  box.size.center(Offset.zero),
                                ); // gets the card's middle position to render the transition
                                _openBoardCreation(position);
                              },
                              child: Image.asset(
                                'assets/images/board creation.png',
                                scale: _menuScale,
                                fit: .contain,
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
