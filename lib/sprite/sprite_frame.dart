import 'package:flutter/material.dart';

/// One frame of a sprite atlas: where it sits in the atlas image and how it is
/// positioned inside its original size.
///
/// A frame's [textureName] is its animation name followed by a number, e.g.
/// `panel_flip_1 0003`.
class SpriteFrame {
  /// Splits a texture name into an animation name and a trailing frame number.
  static final RegExp _reg = RegExp(r'^(.+?)\s*(\d{4})$|^(.+?)\s*(\d+)$');

  /// Matches [name] against [_reg], or returns `null` if it has no number.
  static Match? _frameMatch(String name) => _reg.firstMatch(name.trim());

  /// The animation name part of a match from [_frameMatch].
  static String _prefix(Match match) => (match.group(1) ?? match.group(3)!).trimRight();

  /// The frame number part of a match from [_frameMatch].
  static int _number(Match match) => int.parse(match.group(2) ?? match.group(4)!);

  /// Full name of the frame in the atlas, including its number.
  final String textureName;

  /// The frame's area in the atlas image.
  final Rect srcRect;

  /// Where the trimmed [srcRect] is drawn inside [originalSize].
  final Offset trimOffset;

  /// Size of the frame before it's transparent edges were trimmed.
  final Size originalSize;

  /// Creates a frame from its atlas data.
  const SpriteFrame({
    required this.textureName,
    required this.srcRect,
    required this.trimOffset,
    required this.originalSize,
  });

  /// The width and height of [originalSize].
  ({double width, double height}) get frameSizes =>
      (width: originalSize.width, height: originalSize.height);

  /// The animation name of [textureName], without its frame number.
  String get frameName {
    final match = _frameMatch(textureName);
    if (match == null) {
      throw FormatException('Sprite frame has no numeric suffix: $textureName');
    }

    return _prefix(match);
  }

  /// The number at the end of [textureName].
  int get frameNumber {
    final match = _frameMatch(textureName);
    if (match == null) {
      throw FormatException('Sprite frame has no numeric suffix: $textureName');
    }

    return _number(match);
  }
}

/// The frames of a sprite atlas, with lookups by animation name.
class SpriteFrameCollection {
  /// The frames in insertion order, with no duplicate texture names.
  final List<SpriteFrame> _frames = [];

  /// Creates an empty collection.
  SpriteFrameCollection();

  /// Number of frames in the collection.
  int get numOfFrames => _frames.length;

  /// Every valid index into the collection.
  List<int> get indices => List.generate(_frames.length, (index) => index);

  /// Adds [frame] unless a frame with the same texture name already exists.
  void addFrame(SpriteFrame frame) {
    if (!_frames.any((f) => f.textureName == frame.textureName)) {
      _frames.add(frame);
    }
  }

  /// Removes the frame at [index]; does nothing if [index] is `null`.
  void removeFrame({int? index}) {
    if (index == null) return;
    _frames.removeAt(index);
  }

  /// Returns the frame at [index].
  SpriteFrame operator [](int index) => _frames[index];

  /// Returns the frames whose animation name is [prefix], ordered by frame
  /// number.
  ///
  /// Returns an empty list if [prefix] is `null`.
  List<SpriteFrame> getFramesByPrefix({String? prefix}) {
    if (prefix == null) return [];

    final prefixFrames = <SpriteFrame>[];

    for (var frame in _frames) {
      final match = SpriteFrame._frameMatch(frame.textureName);
      if (match != null && SpriteFrame._prefix(match) == prefix) {
        prefixFrames.add(frame);
      }
    }
    return prefixFrames..sort((a, b) => a.frameNumber.compareTo(b.frameNumber));
  }

  /// Looks up the frame named [prefix] followed by [index] zero-padded to four
  /// digits, or returns `null` if none matches.
  SpriteFrame? getFrame({required String prefix, required int index}) {
    final name = '$prefix${index.toString().padLeft(4, '0')}';

    try {
      final frame = _frames.firstWhere((frame) => frame.frameName == name);
      return frame;
    } on Exception catch (e) {
      return null;
    }
  }

  /// Returns the frame whose full texture name is [frameName], or `null`.
  SpriteFrame? getFrameByName({required String frameName}) {
    for (final frame in _frames) {
      if (frame.textureName == frameName) return frame;
    }
    return null;
  }
}
