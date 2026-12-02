import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:panel_puzzle/sprite/sprite_data.dart';

/// Plays frame-by-frame animations from a [SpriteAtlasData].
///
/// An animation is the set of atlas frames that share a name prefix. Listeners
/// (such as [AnimatedSprite]) are notified whenever the [currentFrame] changes.
class SpriteAnimationController extends ChangeNotifier {
  /// The atlas the animations come from.
  late final SpriteAtlasData atlas;

  /// Plays the animation frame by frame.
  late final Ticker _ticker;

  /// Texture names of the frames being played, in order.
  List<String> _frames = [];

  /// Frames per second used when [play] gets no `fps`.
  int _defaultFps;

  /// Whether animations loop when [play] gets no `loop`.
  bool _defaultLoop;

  /// Number of full passes after which playback finishes, or `null` for no limit.
  int? _maxLoops;

  /// Number of full passes played so far.
  int _completedLoops = 0;

  /// Called function once when the current playback animation finishes.
  VoidCallback? _onComplete;

  /// Playback time that has been turned into frame steps so far.
  Duration _elapsed = Duration.zero;

  /// Latest playback time seen, including time before the last pause.
  Duration _lastTimestamp = Duration.zero;

  /// Playback time already used before the ticker was last restarted.
  Duration _tickerOffset = Duration.zero;

  /// Playback time at which to stop and hold the current frame, or `null`.
  Duration? _durationLimit;

  /// Index into [_frames] of the frame being shown.
  int _currentIndex = 0;

  /// Whether an animation is currently advancing.
  bool _isPlaying = false;

  /// Creates a controller for [atlas].
  ///
  /// [vsync] provides the ticker. Animations default to [defaultFps] frames per
  /// second (12 being the default) and to looping if [defaultLoop] is `true`.
  SpriteAnimationController({
    required this.atlas,
    required TickerProvider vsync,
    int? defaultFps,
    bool? defaultLoop,
  }) : _defaultFps = defaultFps ?? 12,
       _defaultLoop = defaultLoop ?? false {
    _ticker = vsync.createTicker(_onTick);
  }

  /// Loads the cached atlas for [filename] through [SpriteDataCollection].
  Future<SpriteAtlasData> acquireSpriteData(String filename) async {
    return SpriteDataCollection.acquireData(filename);
  }

  /// Texture name of the frame to show, or an empty string if nothing has been played yet.
  String get currentFrame => _frames.isEmpty ? '' : _frames[_currentIndex];

  /// Whether an animation is currently playing or not.
  bool get isPlaying => _isPlaying;

  /// Plays the animation made of the frames named [prefix].
  ///
  /// [fps] and [loop] default to the values used by the previous playback (or
  /// the constructor's). If [repeatCount] is set, playback stops after that
  /// many passes even when looping. [onComplete] is called once when playback
  /// finishes on its last frame. If [restart] is `false`, the animation
  /// continues from the current frame instead of the first one.
  void play(
    String prefix, {
    int? fps,
    bool? loop,
    int? repeatCount,
    VoidCallback? onComplete,
    bool restart = true,
  }) {
    _startPlayback(
      prefix,
      fps: fps,
      loop: loop,
      repeatCount: repeatCount,
      onComplete: onComplete,
      restart: restart,
    );
  }

  /// Shared implementation of the play methods.
  ///
  /// Starts at the frame numbered [frameNumber] (the first frame if `null`)
  /// and, if [duration] is set, holds the current frame once that much playback time has passed.
  void _startPlayback(
    String prefix, {
    int? fps,
    bool? loop,
    int? repeatCount,
    VoidCallback? onComplete,
    bool restart = true,
    int? frameNumber,
    Duration? duration,
  }) {
    final matchedFrames = atlas.frameCollection.getFramesByPrefix(prefix: prefix);

    if (matchedFrames.isEmpty) {
      throw ArgumentError('No frames found for this prefix: \'$prefix\'');
    }

    final startIndex = frameNumber == null
        ? 0
        : matchedFrames.indexWhere((frame) => frame.frameNumber == frameNumber); // starts at certain frame number
    if (startIndex < 0) {
      throw ArgumentError(
        'No frame found for prefix: \'$prefix\', index: $frameNumber',
      );
    }
    final playbackFps = fps ?? _defaultFps;
    if (playbackFps <= 0 || playbackFps > Duration.microsecondsPerSecond) {
      throw ArgumentError.value(
        playbackFps,
        'fps',
        'Must be between 1 and 1000000',
      );
    }
      // sets the animation controller's new configuration for animation
    _frames = matchedFrames.map((frame) => frame.textureName).toList();
    _defaultFps = playbackFps;
    _defaultLoop = loop ?? _defaultLoop;
    _maxLoops = repeatCount;
    _onComplete = onComplete;
    _durationLimit = duration;

    if (restart) {
      _currentIndex = startIndex;
      _completedLoops = 0;
      _elapsed = Duration.zero;
      _lastTimestamp = Duration.zero;
      _tickerOffset = Duration.zero;
      if (_isPlaying) {
        _ticker.stop();
        _isPlaying = false;
      }
    } else if (_currentIndex >= _frames.length) {
      _currentIndex = _frames.length - 1;
    }

    if (!_isPlaying) {
      _tickerOffset = _lastTimestamp;
      _isPlaying = true;
      _ticker.start();
    }
    notifyListeners(); // updates the sprite
  }

  /// Pauses playback on the current frame; does nothing if already paused.
  void pause() {
    if (!_isPlaying) return;
    _isPlaying = false;
    _ticker.stop();
  }

  /// Continues a paused animation; does nothing if one is already playing or none has been started.
  void resume() {
    if (_isPlaying || _frames.isEmpty) return;
    _tickerOffset = _lastTimestamp;
    _isPlaying = true;
    _ticker.start();
  }

  /// Loops until [duration] of active playback has elapsed, then holds that frame.
  void playLoopedDuration(
    String prefix,
    Duration duration, {
    int? fps,
    VoidCallback? onComplete,
  }) {
    if (duration <= Duration.zero) {
      throw ArgumentError.value(duration, 'duration', 'Must be positive');
    }
    _startPlayback(
      prefix,
      fps: fps,
      loop: true,
      onComplete: onComplete,
      duration: duration,
    );
  }

  /// Starts playback from the numeric atlas suffix using the current FPS and loop settings.
  void setOnFrame(String prefix, int frameIndex, {VoidCallback? onComplete}) {
    _startPlayback(prefix, frameNumber: frameIndex, onComplete: onComplete);
  }

  /// Advances the animation to match [timestamp], the ticker's elapsed time.
  ///
  /// Finishes the animation when it runs past its last frame without looping,
  /// reaches its repeat count, or reaches its duration limit.
  /// It serves as the main core function to play a animation and calls the [onComplete] when completed
  void _onTick(Duration timestamp) {
    if (_frames.isEmpty) return;

    _lastTimestamp = _tickerOffset + timestamp;

    final durationReached =  _durationLimit != null && _lastTimestamp >= _durationLimit!;

    final effectiveTimestamp = durationReached ? _durationLimit! : _lastTimestamp;

    final frameDurationMicros = (1000000 / _defaultFps).round(); //fps in ticks

    final deltaMicros = effectiveTimestamp.inMicroseconds - _elapsed.inMicroseconds;

    if (deltaMicros >= frameDurationMicros) {
      final steps = deltaMicros ~/ frameDurationMicros;
      _elapsed = Duration(
        microseconds: _elapsed.inMicroseconds + (steps * frameDurationMicros),
      );

      final nextIndex = _currentIndex + steps;

      if (nextIndex >= _frames.length) {
        _completedLoops += nextIndex ~/ _frames.length;

        if (_maxLoops != null && _completedLoops >= _maxLoops!) {
          _finishAnimation();
          return;
        } else if (!_defaultLoop && _maxLoops == null) {
          _finishAnimation();
          return;
        }

        _currentIndex = nextIndex % _frames.length;
      } else {
        _currentIndex = nextIndex;
      }

      if (!durationReached) notifyListeners(); //switches to next frame
    }
    if (durationReached) _finishAnimation(holdCurrentFrame: true);
  }

  /// Stops playback, notifies listeners and calls the completion callback.
  ///
  /// Ends on the last frame unless [holdCurrentFrame] is `true`.
  void _finishAnimation({bool holdCurrentFrame = false}) {
    if (!holdCurrentFrame) _currentIndex = _frames.length - 1;
    _isPlaying = false;
    _ticker.stop();
    _durationLimit = null;
    final onComplete = _onComplete;
    _onComplete = null;
    notifyListeners();

    onComplete?.call();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}
