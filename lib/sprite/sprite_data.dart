import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:panel_puzzle/sprite/sprite_frame.dart';
import 'package:xml/xml.dart';

/// A sprite atlas: its image and the frames cut from it.
class SpriteAtlasData {
  /// The atlas image that holds every frame.
  final ui.Image image;

  /// The frames in [image].
  final SpriteFrameCollection frameCollection;

  /// Creates atlas data from [image] and its [frameCollection].
  SpriteAtlasData({required this.image, required this.frameCollection});
}

/// Loads and caches sprite atlases from `assets/sprites/`.
///
/// Each atlas is a PNG with a matching XML file of the same name that describes its frames.
class SpriteDataCollection {
  /// Loaded atlases, by file name.
  static final Map<String, SpriteAtlasData> _spriteCache = {};

  /// Atlases being loaded right now.
  static final Map<String, Future<SpriteAtlasData>> _loading = {};

  /// Counter of atlases acquired minus atlases released.
  static int _references = 0;

  /// Number of atlases in the cache.
  static int get numOfAssetsLoaded => _spriteCache.length;

  /// Current value of the reference counter.
  static int get currReferences => _references;

  /// File names of the cached atlases.
  static List<String> get assetNames => _spriteCache.keys.toList();

  /// Loads and caches every PNG/XML atlas pair declared under assets/sprites.
  static Future<void> loadAll() async {
    const spritePath = 'assets/sprites/';
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle); // gets all files from 'assets'

    final paths = manifest
        .listAssets()
        .where((path) => path.startsWith(spritePath))
        .toSet();

    final stems =
        paths
            .where((path) => path.endsWith('.png') || path.endsWith('.xml'))
            .map((path) => path.substring(0, path.length - 4))
            .toSet()
            .toList()..sort();

    if (stems.isEmpty) {
      throw StateError('No sprite atlases found under $spritePath');
    }

    final filenames = <String>{};

    for (final stem in stems) {
      if (!paths.contains('$stem.png') || !paths.contains('$stem.xml')) {
        throw StateError('Sprite atlas requires both $stem.png and $stem.xml');
      }

      final filename = stem.substring(stem.lastIndexOf('/') + 1);

      if (!filenames.add(filename)) {
        throw StateError('Duplicate sprite atlas name: $filename found');
      }
    }
    for (final filename in filenames) {
      await acquireData(filename);
    }
  }

  /// Returns the atlas named [filename] (without extension), loading it on the
  /// first request and reusing the cached copy afterwards.
  static Future<SpriteAtlasData> acquireData(String filename) async {
    if (_spriteCache[filename] != null) return _spriteCache[filename]!;

    final pending = _loading[filename];
    if (pending != null) return pending;
    
    final future = _load(filename);
    _loading[filename] = future;
    try {
      final data = await future;
      _spriteCache[filename] = data;
      _references++;
      return data;
    } finally {
      _loading.remove(filename);
    }
  }

  /// Removes the atlas named [filename] from the cache.
  static release(String filename) {
    _spriteCache.remove(filename);
    _references--;
  }

  /// Loads the atlas named [filename] from the asset bundle.
  ///
  /// Throws an error if 'PNG' file and 'XML' file do not match.
  static Future<SpriteAtlasData> _load(String filename) async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final assets = manifest.listAssets();

    final images = assets
        .where(
          (asset) =>
              asset.startsWith('assets/sprites/') && asset.endsWith('/$filename.png'),
        )
        .toList();

    final xmlFiles = assets
        .where(
          (asset) =>
              asset.startsWith('assets/sprites/') && asset.endsWith('/$filename.xml'),
        )
        .toList();

    // compares the names of the files
    if (images.length != 1 ||
        xmlFiles.length != 1 ||
        images.single.substring(0, images.single.length - 4) !=
            xmlFiles.single.substring(0, xmlFiles.single.length - 4)) {
      throw StateError(
        'Expected one matching PNG/XML sprite atlas for "$filename"',
      );
    }

    final image = await _atlasSourceImage(images.single);
    try {
      final spriteFrames = await _atlasSpriteFrames(xmlFiles.single);
      return SpriteAtlasData(image: image, frameCollection: spriteFrames);
    } catch (_) {
      image.dispose();
      rethrow;
    }
  }

  /// Decodes the atlas image at the asset path [imgPath].
  static Future<ui.Image> _atlasSourceImage(String imgPath) async {
    final ByteData data = await rootBundle.load(imgPath);
    final Uint8List bytes = data.buffer.asUint8List();

    return await decodeImageFromList(bytes);
  }

  /// Parses the `SubTexture` entries of the atlas XML at the asset path [xmlPath] into frames.
  /// 
  /// Returns the [SpriteFrameCollection] of frames.
  static Future<SpriteFrameCollection> _atlasSpriteFrames(String xmlPath) async {
    final xmlString = await rootBundle.loadString(xmlPath);
    final xmlDoc = XmlDocument.parse(xmlString);

    final frameCollection = SpriteFrameCollection();

    for (var element in xmlDoc.findAllElements('SubTexture')) {
      final name = element.getAttribute('name')!;

      final x = double.parse(element.getAttribute('x')!);
      final y = double.parse(element.getAttribute('y')!);

      final width = double.parse(element.getAttribute('width')!);
      final height = double.parse(element.getAttribute('height')!);

      final frameX = double.parse(element.getAttribute('frameX') ?? '0');
      final frameY = double.parse(element.getAttribute('frameY') ?? '0');

      final frameWidth = double.parse(
        element.getAttribute('frameWidth') ?? '$width',
      );

      final frameHeight = double.parse(
        element.getAttribute('frameHeight') ?? '$height',
      );

      final SpriteFrame frame = SpriteFrame(
        textureName: name,
        srcRect: Rect.fromLTWH(x, y, width, height),
        trimOffset: Offset(-frameX, -frameY),
        originalSize: Size(frameWidth, frameHeight),
      );

      frameCollection.addFrame(frame);
    }
    return frameCollection;
  }
}
