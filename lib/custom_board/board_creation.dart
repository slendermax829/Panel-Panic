import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:panel_puzzle/shared/board_entry.dart';
import 'package:panel_puzzle/custom_board/custom_board.dart';
import 'package:panel_puzzle/shared/transition.dart';
import 'package:pixelarticons/pixel.dart';

/// The editing modes of the board creator.
/// 
/// [Design] Sets the puzzle's starting layout by toggling panels directly.
/// 
/// [Puzzle] Records the solution steps by tapping panels, which flips them and their neighbors.
enum BoardMode {
  Design,
  Puzzle,
}

/// Screen for creating a custom puzzle board, or editing / deleting a saved one.
///
/// The player first lays out the starting panels in [BoardMode.Design], then
/// records the solution as a list of taps in [BoardMode.Puzzle]. The board can
/// be saved, and deleted when editing, through [BoardJsonWriter].
class BoardCreationMode extends StatefulWidget {
  /// Id of the saved board to edit, or `null` to create a new board.
  final int? _entryId;

  /// Creates the board creation screen, editing the board with [entryId] if one is given.
  BoardCreationMode({
    super.key, 
    int? entryId
  }) : this._entryId = entryId;

  @override
  State<BoardCreationMode> createState() => _BoardCreationModeState();
}

class _BoardCreationModeState extends State<BoardCreationMode> {
  /// Smallest selectable grid size.
  static const int _minGridSize = 3;

  /// Largest selectable grid size.
  static const int _maxGridSize = 10;

  /// The date shown in the board configuration drawer.
  static final _today = DateTime.now();

  /// Used to open and close the drawers both for left and right sides.
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  /// Validates the board name and author fields before saving.
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _boardNameController;
  late final TextEditingController _authorController;

  /// Whether the current board has been saved (or deleted).
  bool _isSaved = false;

  /// Id of the board being edited, or `null` until a new board is first saved.
  int? _entryId;

  /// Number of panels per side of the square grid.
  int _gridSize = 3;

  /// The mode the player is currently editing in.
  BoardMode _currMode = .Design;

  /// Initial layout the player builds in Design mode.
  late List<bool> _designBoard;

  /// Working board while recording steps in Puzzle mode.
  late List<bool> _board;

  /// Tapped panel indices, in order.
  late List<int> _steps;

  /// Today's date formatted for display, e.g. `Dec 1, 2026`.
  String get _dateOnly => DateFormat.yMMMd().format(_today);

  /// Total number of panels on the grid.
  int get _numOfPanels => _gridSize * _gridSize;

  /// The panel used in the last step can't be used again until that step is undone.
  int? get _blockedPanel => _steps.isEmpty ? null : _steps.last;

  /// Color for the current mode.
  Color get _modeColor =>
      _currMode == .Puzzle ? Colors.tealAccent : Colors.orangeAccent;

  @override
  void initState() {
    super.initState();
    _boardNameController = TextEditingController();
    _authorController = TextEditingController();

    _designBoard = List.filled(_numOfPanels, false);
    _board = List.from(_designBoard);
    _steps = [];

    final id = _entryId = widget._entryId;
    if (id != null) _loadExistingBoard(id); // current board is saved from json file
  }

  /// Loads the saved board with [id] and fills the form, grid and steps with it.
  Future<void> _loadExistingBoard(int id) async {
    final entry = await getExistingBoard(id);
    if (!mounted || entry == null) return;

    setState(() {
      _boardNameController.text = entry.name ?? '';
      _authorController.text = entry.authorName ?? '';
      _gridSize = entry.gridSize ?? 3;
      _designBoard = List.from(
        entry.startBoard ?? List.filled(_numOfPanels, false),
      );
      _board = List.from(entry.endBoard ?? _designBoard);
      _steps = List.from(entry.steps ?? []);
    });
  }

  @override
  void dispose() {
    _boardNameController.dispose();
    _authorController.dispose();
    super.dispose();
  }

  /// Returns the saved board with [id], or `null` if it doesn't exist.
  Future<BoardEntry?> getExistingBoard(int id) async =>
      await BoardJsonWriter.get(id);

  /// Validates the form and saves the board, creating it or updating the
  /// existing one.
  ///
  /// Shows a message instead of saving if a required field is empty or no
  /// steps have been recorded.
  void _saveBoard() async {
    if (!_formKey.currentState!.validate()) {
      _showMessenger(msg: 'Please fill the required forms', color: Colors.red);
      return;
    }

    if (_steps.isEmpty) {
      _showMessenger(msg: 'No steps are listed enter at least one step',color: Colors.red);
      return;
    }

    final editedEntry = BoardEntry( // creates a board instance, id = null if new or id != null if edited
      id: _entryId,
      name: _boardNameController.text,
      authorName: _authorController.text,
      gridSize: _gridSize,
      startBoard: _designBoard,
      endBoard: _board,
      steps: _steps,
    );

    try {
      await BoardJsonWriter.save(editedEntry);
      if (!mounted) return;
      final isNew = _entryId == null;
      // Later saves of the same screen update this board instead of adding a duplicate.
      _entryId = editedEntry.id;
      isNew
          ? _showMessenger(
              msg: 'Successfully created: ${_boardNameController.text} ',
              color: Colors.lightGreen,
            )
          : _showMessenger(
              msg: 'Successfully edited: ${_boardNameController.text} ',
              color: Colors.lightGreen,
            );
      _isSaved = true;
    } catch (e) {
      _showMessenger(
        msg: 'Error trying to save / edit board: $e',
        color: Colors.red,
      );
    }
  }

  /// Asks for confirmation, then deletes the board being edited and exits.
  void _deleteBoard() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Center(child: Text('Delete Board?')),
          content: Column(
            mainAxisAlignment: .center,
            mainAxisSize: .min,
            children: [
              const Text('Are you sure you want to delete this board'),
            ],
          ),
          actionsAlignment: .center,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Confirm'),
            ),
          ],
        );
      },
    );

    if (mounted && confirm!) {
      try {
        await BoardJsonWriter.deleteEntry(widget._entryId!);
        if (!mounted) return;
        _isSaved = true;
        _exit();
      } catch (e) {
        _showMessenger(
          msg: 'Error trying to delete board: $e',
          color: Colors.red,
        );
      }
    }
  }

  /// Leaves the screen with a circle transition.
  ///
  /// Asks for confirmation first unless the board has already been saved.
  void _exit() async {
    final confirm = _isSaved
        ? true
        : await showDialog<bool>(
            barrierDismissible: false,
            context: context,
            builder: (context) {
              return AlertDialog(
                title: const Center(child: Text('Exit?')),
                content: Column(
                  mainAxisAlignment: .center,
                  mainAxisSize: .min,
                  children: [
                    const Text(
                      'Are you sure you want to exit?\n You have not saved a board.',
                    ),
                  ],
                ),
                actionsAlignment: .center,
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(true),
                    child: const Text('Confirm'),
                  ),
                ],
              );
            },
          );

    if (mounted && confirm!) {
      final navigator = Navigator.of(context);

      CirclePulseTransition.of(context).trigger(
        onMidPoint: () {
          // An open drawer consumes the first pop, so dismiss it before leaving the page.
          final scaffold = _scaffoldKey.currentState;
          if (scaffold != null &&
              (scaffold.isDrawerOpen || scaffold.isEndDrawerOpen)) {
            navigator.pop();
          }
          navigator.pop();
        },
      );
    }
  }

  /// Shows a two-second snack bar with [msg] on a [color] background.
  void _showMessenger({String? msg, Color? color}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: Duration(seconds: 2),
        backgroundColor: color,
        content: Text(
          msg ?? 'unknown msg',
          style: TextStyle(color: Colors.white),
        ),
      ),
    );
  }

  /// Switches to [mode], clearing the recorded steps and restoring the working
  /// board to the designed layout.
  void _setMode(BoardMode mode) {
    if (mode == _currMode) return;

    setState(() {
      _currMode = mode;
      _steps.clear();
      _board = List.from(_designBoard);
    });
  }

  /// Sets the grid to [size] x [size], which clears the layout and any steps.
  void _setGridSize(int size) {
    setState(() {
      _gridSize = size;
      _designBoard = List.filled(_numOfPanels, false);
      _board = List.from(_designBoard);
      _steps.clear();
    });
  }

  /// Replaces the designed layout with a random design.
  void _randomizePanels() {
    final Random rand = Random();
    setState(() {
      _designBoard = List.generate(_numOfPanels, (_) => rand.nextBool());
    });
  }

  /// Handles a tap on the panel at [index].
  ///
  /// In Design mode the panel is toggled. In Puzzle mode the tap is applied
  /// with [_applyFlipLogic] and recorded as a step, unless the panel was used
  /// in the previous step.
  void _onPanelTap(int index) {
    switch (_currMode) {
      case .Design:
        setState(() => _designBoard[index] = !_designBoard[index]);

      case .Puzzle:
        if (index == _blockedPanel) {
          _showMessenger(
            msg: 'This panel was used in the previous step. Undo that step to use that panel again.',
            color: Colors.red,
          );
          return;
        }

        setState(() {
          _applyFlipLogic(_board, index);
          _steps.add(index);
        });
    }
  }

  /// Reverts the most recent step, if any exists.
  void _undoStep() {
    if (_steps.isEmpty) return;

    setState(() {
      // Flipping is its own inverse, so re-applying the last step reverts it.
      _applyFlipLogic(_board, _steps.removeLast());
    });
  }

  /// Clears all recorded steps and restores the working board.
  ///
  /// In Design mode the layout is also cleared.
  void _resetBoard() {
    setState(() {
      _steps.clear();
      if (_currMode == .Design) {
        _designBoard = List.filled(_numOfPanels, false); // resets board panels flipped to one side only
      }
      _board = List.from(_designBoard);
    });
  }

  /// Flips the panel at [index] and its (up to eight) surrounding panels in
  /// [board], ignoring neighbors that fall outside the grid.
  void _applyFlipLogic(List<bool> board, int index) {
    final int centerRow = index ~/ _gridSize;
    final int centerCol = index % _gridSize;

    for (int rowOffset = -1; rowOffset <= 1; rowOffset++) {
      for (int colOffset = -1; colOffset <= 1; colOffset++) {
        final int targetRow = centerRow + rowOffset;
        final int targetCol = centerCol + colOffset;

        if (targetRow >= 0 &&
            targetRow < _gridSize &&
            targetCol >= 0 &&
            targetCol < _gridSize) {
          final int targetIndex = targetRow * _gridSize + targetCol;
          board[targetIndex] = !board[targetIndex];
        }
      }
    }
  }

  /// Describes the panel at [index] as a 1-based row and column, e.g.
  /// `Row 2, Col 3`.
  String _stepLabel(int index) => 'Row ${index ~/ _gridSize + 1}, Col ${index % _gridSize + 1}';

  @override
  Widget build(BuildContext context) {
    final bool isDesign = _currMode == .Design;

    return Scaffold(
      key: _scaffoldKey,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => _exit(),
          icon: const Icon(Icons.arrow_back_ios),
        ),
        title: const Text(
          'Custom Board Creation',
          style: TextStyle(fontFamily: 'GameFonts', fontSize: 36),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Pixel.pencil),
            tooltip: 'Edit Board',
            onPressed: () => _scaffoldKey.currentState?.openDrawer(),
          ),
          IconButton(
            icon: const Icon(Pixel.listbox),
            tooltip: 'Puzzle Steps',
            onPressed: () => _scaffoldKey.currentState?.openEndDrawer(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: Colors.purple.shade300,
        foregroundColor: Colors.white,
        tooltip: 'Reset Board',
        onPressed: _resetBoard,
        shape: CircleBorder(side: BorderSide(color: Colors.yellow, width: 2.5)),
        child: const Icon(Pixel.reload),
      ),
      drawer: Drawer(
        child: Column(
          mainAxisAlignment: .spaceBetween,
          children: [
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: .start,
                  spacing: 16,
                  children: [
                    const Text(
                      'Board Configuration',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text('Date: $_dateOnly', style: TextStyle(fontSize: 16)),
                    const Divider(height: 1),
                    Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: .start,
                        spacing: 15,
                        children: [
                          TextFormField(
                            controller: _boardNameController,
                            decoration: const InputDecoration(
                              icon: Icon(Pixel.pencil),
                              labelText: 'Board name',
                              border: OutlineInputBorder(),
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'A name must be filled out';
                              }
                              return null;
                            },
                          ),
                          TextFormField(
                            controller: _authorController,
                            decoration: const InputDecoration(
                              icon: Icon(Pixel.bookopen),
                              labelText: 'Author',
                              border: OutlineInputBorder(),
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'A author for this board must filled out';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                    Text(
                      'Grid size: $_gridSize x $_gridSize',
                      style: TextStyle(fontSize: 18),
                    ),
                    Slider(
                      value: _gridSize.toDouble(),
                      min: _minGridSize.toDouble(),
                      max: _maxGridSize.toDouble(),
                      divisions: _maxGridSize - _minGridSize,
                      label: '$_gridSize',
                      onChanged: isDesign
                          ? (value) => _setGridSize(value.round())
                          : null,
                    ),
                    OutlinedButton.icon(
                      onPressed: isDesign ? _randomizePanels : null,
                      icon: const Icon(Icons.shuffle),
                      label: const Text('Randomize layout'),
                    ),
                    if (!isDesign)
                      const Text('Switch to Design mode to change the layout.'),
                  ],
                ),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: .bottomRight,
                child: Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Row(
                    mainAxisAlignment: .spaceEvenly,
                    spacing: 5,
                    children: [
                      FilledButton.icon(
                        icon: Icon(Pixel.save),
                        onPressed: () => _saveBoard(),
                        label: const Text('Save'),
                      ),
                      if (widget._entryId != null)
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.redAccent,
                            foregroundColor: Colors.white,
                          ),
                          icon: Icon(Pixel.delete),
                          onPressed: () => _deleteBoard(),
                          label: const Text('Delete'),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      endDrawer: Drawer(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: .start,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Puzzle Steps (${_steps.length})',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: _steps.isEmpty
                    ? const Center(child: Text('No steps yet'))
                    : ListView.builder(
                        itemCount: _steps.length,
                        itemBuilder: (context, i) => ListTile(
                          leading: CircleAvatar(
                            backgroundColor: (i + 1) == _steps.length
                                ? Colors.greenAccent
                                : null,
                            child: Text('${i + 1}'),
                          ),
                          title: Text(_stepLabel(_steps[i])),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          child: Column(
            mainAxisAlignment: .spaceEvenly,
            children: [
              Text(
                _currMode.name.toUpperCase(),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 25,
                  letterSpacing: 7,
                  color: _modeColor,
                  decoration: TextDecoration.underline,
                  decorationColor: _modeColor,
                ),
              ),
              SegmentedButton<BoardMode>(
                style: SegmentedButton.styleFrom(
                  side: BorderSide(color: Colors.white),
                  backgroundColor: Colors.purple.shade200,
                  selectedBackgroundColor: _currMode == .Design
                      ? Colors.orangeAccent
                      : Colors.tealAccent,
                  selectedForegroundColor: Colors.grey.shade700,
                ),
                segments: const [
                  ButtonSegment(
                    value: BoardMode.Design,
                    icon: Icon(Icons.grid_on),
                    label: Text('Layout'),
                  ),
                  ButtonSegment(
                    value: BoardMode.Puzzle,
                    icon: Icon(Icons.touch_app),
                    label: Text('Steps'),
                  ),
                ],
                selected: {_currMode},
                onSelectionChanged: (selection) => _setMode(selection.first),
              ),
              Expanded(
                child: Transform.scale(
                  scale: .75,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(14.0),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: CustomBoard(
                          boardSize: _gridSize,
                          panels: isDesign ? _designBoard : _board,
                          mode: _currMode,
                          onPanelTap: _onPanelTap,
                          blockedPanel: _blockedPanel,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (isDesign)
                Text(
                  'Tap panels to set the initial layout',
                  style: TextStyle(fontSize: 20, color: _modeColor),
                )
              else
                Row(
                  mainAxisAlignment: .center,
                  spacing: 16,
                  children: [
                    Text(
                      'Steps: ${_steps.length}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: _modeColor,
                        fontSize: 20,
                      ),
                    ),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: Size(70, 50)),
                      onPressed: _steps.isEmpty ? null : _undoStep,
                      icon: const Icon(Icons.undo, color: Colors.amberAccent),
                      label: const Text(
                        'Undo step',
                        style: TextStyle(
                          color: Colors.amberAccent,
                          fontSize: 20,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
