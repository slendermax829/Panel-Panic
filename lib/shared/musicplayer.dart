import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';

/// Plays the looping background music for the game.
class MusicPlayer {
  /// The shared audio player backing all playback.
  static final AudioPlayer _musicPlayer = AudioPlayer();

  /// Name of the track to be played.
  ///
  /// The file is looked up from `assets/music/`.
  static final String _filename = 'dire dire docks';

  /// Loads the track named [_filename] and plays it.
  static Future<void> play() async{
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);

    final assets = manifest.listAssets();

    final musicPath = assets.firstWhere((asset) =>
        asset.startsWith('assets/music/') && asset.endsWith('/$_filename.mp3'));

    await _musicPlayer.setAsset(musicPath);
    await _musicPlayer.setVolume(.40); // volume is 40% change it's loud or not
    await _musicPlayer.setLoopMode(LoopMode.one); // Loop
    await _musicPlayer.play();
  }

  /// Stops playback and resets the player's position.
  static Future<void> stop() => _musicPlayer.stop();

  /// Releases the resources held by the shared player.
  static Future<void> dispose() => _musicPlayer.dispose();
}