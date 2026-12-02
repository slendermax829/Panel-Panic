import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';

/// A custom puzzle board: its starting layout, the recorded solution and the
/// player's best clear time.
///
/// Entries are serialized with [toJson] and [fromJson] and persisted by
/// [BoardJsonWriter].
class BoardEntry {
  /// Unique per entry so it can be updated or deleted later.
  final int id;

  /// Display name of the board.
  String? name;

  /// Name of the player who created the board.
  String? authorName;

  /// Number of panels per side of the squared grid.
  int? gridSize;

  /// Panel states where the puzzle starts from.
  List<bool>? startBoard;

  /// Panel states where the player must try to match
  List<bool>? endBoard;

  /// Indices of the tapped panels that solve the puzzle, in order.
  List<int>? steps;

  /// The player's best clear time, or `null` if the board hasn't been cleared yet.
  Duration? clearTime;

  /// When the board was created.
  DateTime? date;

  /// Creates a board entry.
  ///
  /// A missing [id] defaults to the current time in microseconds, a missing
  /// [date] to [DateTime.now], and missing lists to empty ones. The lists are stored as
  /// unmodifiable copies, they cannot be edited.
  BoardEntry({
    int? id,
    this.name,
    this.authorName,
    this.gridSize,
    List<bool>? startBoard,
    List<bool>? endBoard,
    List<int>? steps,
    this.clearTime,
    DateTime? date,
  })  : date = date ?? DateTime.now(),
        id = id ?? DateTime.now().microsecondsSinceEpoch.toInt(),
        startBoard = List.unmodifiable(startBoard ?? []),
        endBoard = List.unmodifiable(endBoard ?? []),
        steps = List.unmodifiable(steps ?? []);

  /// Creates an entry from the map produced by [toJson].
  factory BoardEntry.fromJson(Map<String, dynamic> json) {
    final clearTime = json['clearTimeMs'] as int?;

    final jsonEntry = BoardEntry(
      id: json['id'] as int,
      name: json['name'] as String,
      authorName: json['authorName'] as String,
      gridSize: json['gridSize'] as int,
      startBoard: (json['startBoard'] as List).cast<bool>(),
      endBoard: (json['endBoard'] as List).cast<bool>(),
      steps: ((json['steps'] as List?) ?? []).cast<int>(),
      clearTime: clearTime == null ? null : Duration(milliseconds: clearTime),
      date: DateTime.parse(json['date'] as String),
    );

    return jsonEntry;
  }

  /// Converts this entry to a JSON-encodable map.
  ///
  /// The clear time is stored in milliseconds under `clearTimeMs`.
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'authorName': authorName,
        'gridSize': gridSize,
        'startBoard': startBoard,
        'endBoard': endBoard,
        'steps' : steps,
        'clearTimeMs': clearTime?.inMilliseconds,
        'date': date?.toIso8601String(),
      };

  /// The creation [date] formatted for display, e.g. `December 1, 2026`.
  ///
  /// Falls back to `January 1, 2099` when [date] is `null`.
  String get dateFormat => DateFormat.yMMMMd().format(date ?? DateTime(2099,1,1));

  /// The [clearTime] as `HH:MM:SS`, or `Not set` if the board hasn't been cleared.
  String get clearTimeFormat => clearTime == null ? 'Not set' : formatTime(clearTime!);

  /// Formats [time] as zero-padded `HH:MM:SS`.
  static String formatTime(Duration time) {
    final hours = time.inHours.toString().padLeft(2, '0');
    final minutes = time.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = time.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }
}

/// Stores every custom board in one JSON file:
///
/// The file is located in the app specified documents directory.
class BoardJsonWriter {
  /// Name of the storage file, without the `.json` extension.
  static const _fileName = 'custom_boards';

  /// Version written to the file's `version` field.
  static const _version = 1;

  /// Encoder used to pretty-print the file.
  static const _encoder = JsonEncoder.withIndent('   ');

  /// Conducts read-modify-write cycles so quick successive saves can't overwrite each other.
  /// 
  /// It acts as a safe way to ensure nothing gets overwritten, preventing things such as failed saving
  /// or preventing json data corruption
  static Future<void> _queue = Future.value();

  /// Returns the `[fileName].json` file in the app documents directory.
  static Future<File> _getFile(String fileName) async {
    final dir = await getApplicationDocumentsDirectory();

    return File('${dir.path}/$fileName.json');
  }

  /// Creates the json file itself.
  static Future<void> _createFile() async {
    final file = await _getFile(_fileName);

    await file.create(recursive: true);
  }

  /// Runs an [action] after all previously queued actions have finished it acts as a queue.
  static Future<T> _synchronized<T>(Future<T> Function() action) {
    final result = _queue.then((_) => action());
    _queue = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  /// Reads all boards from the storage json file.
  ///
  /// Returns an empty list if the file is missing or empty.
  static Future<List<BoardEntry>> _read() async {
    final file = await _getFile(_fileName);
    if (!await file.exists()) return [];

    final contents = await file.readAsString();
    if (contents.trim().isEmpty) return []; // returns no boards

    try {
      final json = jsonDecode(contents) as Map<String, dynamic>;
      return (json['boards'] as List)
          .map((board) => BoardEntry.fromJson(board as Map<String, dynamic>))
          .toList();
    } on Object catch (e) {
      debugPrint('Could not read $_fileName.json: $e');
      // Keep the unreadable file around instead of overwriting it with an empty list.
      await file.rename('${file.path}.corrupt');
      return []; // returns an empty list of boards as an exception
    }
  }

  /// Replaces or writes the storage file's contents with [boards].
  static Future<void> _write(List<BoardEntry> boards) async {
    final file = await _getFile(_fileName);
    final data = {
      'version': _version,
      'boards': boards.map((board) => board.toJson()).toList(),
    };

    // Write to a temp file first so a crash mid-write can't corrupt the saved boards.
    final temp = File('${file.path}.tmp');

    await temp.writeAsString(_encoder.convert(data), flush: true);
    await temp.rename(file.path); // rename it to the json file
  }

  /// Returns every saved board.
  static Future<List<BoardEntry>> readAll() => _synchronized(_read);

  /// Returns the saved board with [id], or `null` if there is none.
  /// 
  /// `null` is associated with a new board entry
  static Future<BoardEntry?> get(int id) async {
    final boards = await readAll();
    return boards.where((board) => board.id == id).firstOrNull;
  }

  /// Whether no boards are saved.
  static Future<bool> get isEmpty  => _synchronized(() async{
    final boards = await _read();
    return boards.isEmpty;
  });

  /// Appends [entry], or replaces the stored entry with the same id.
  static Future<void> save(BoardEntry entry) => _synchronized(() async {
        final boards = await _read();
        final index = boards.indexWhere((board) => board.id == entry.id);

        if (index == -1) {
          boards.add(entry);
        } else {
          boards[index] = entry;
        }
        await _write(boards);
  });

  /// Records [time] as the personal best of [playedBoard] if it is the first
  /// clear or faster than the saved time, and returns the best time now stored.
  ///
  /// Throws a [StateError] if the saved board no longer exists or its grid
  /// size, start board or end board differ from [playedBoard].
  static Future<Duration> recordClearTime(BoardEntry playedBoard, Duration time) =>
      _synchronized(() async {
        final boards = await _read();
        final index = boards.indexWhere((board) => board.id == playedBoard.id);

        if (index == -1) throw StateError('The board no longer exists.'); // not a saved board
        final board = boards[index];

        if (board.gridSize != playedBoard.gridSize ||
            !listEquals(board.startBoard, playedBoard.startBoard) ||
            !listEquals(board.endBoard, playedBoard.endBoard)) {
          throw StateError('The board has changed since this game started.'); // a check to ensure board data was not changed during gameplay
        }

        final savedTime = board.clearTime;
        if (savedTime == null || time.inMilliseconds < savedTime.inMilliseconds) {
          board.clearTime = Duration(milliseconds: time.inMilliseconds);
          await _write(boards);
        }
        
        return board.clearTime!;
      });

  /// Deletes the board with [id], if it exists.
  static Future<void> deleteEntry(int id) => _synchronized(() async{
      final boards = await _read();
      final index = boards.indexWhere((board) => board.id == id);

      if (index != -1) boards.removeAt(index);
  
      await _write(boards);
  });

  /// Deletes the storage file, and all with its contents.
  static Future<void> delete() => _synchronized(() async {
        final file = await _getFile(_fileName);

        if (await file.exists()) await file.delete();
      });

  /// Removes every saved board but keeps the storage file.
  static Future<void> clear() => _synchronized(() async {
      final emptyBoards = <BoardEntry>[];
      await _write(emptyBoards);
  });

  /// Whether the storage file existed before this call.
  ///
  /// Creates an empty file if it was missing. Returns `false` if the file can't be accessed.
  static Future<bool> doesExist() async {
    try {
      final file = await _getFile(_fileName);
      final response = await file.exists();
      
      if(response == false) await _createFile();

      return response;

    }catch(e){
      return false;
    }
  }
}
