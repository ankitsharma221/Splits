import 'dart:typed_data';
import 'package:flutter/widgets.dart';
import 'photo_store_io.dart' if (dart.library.js_interop) 'photo_store_web.dart'
    as impl;

/// Keeps payment photos somewhere permanent.
///
/// Camera files land in the cache, which Android may clear at any time, and a
/// memory app can't lose its photos. Callers hold on to the returned key.
class PhotoStore {
  PhotoStore._();

  /// Must complete before [image] is used.
  static Future<void> init() => impl.init();

  static Future<String> save(Uint8List bytes) => impl.save(bytes);

  static ImageProvider image(String key) => impl.image(key);

  static Future<Uint8List?> read(String key) => impl.read(key);

  /// Writes a photo back under the key it had when it was backed up.
  static Future<void> restore(String key, Uint8List bytes) =>
      impl.restore(key, bytes);

  static Future<void> delete(String? key) async {
    if (key != null) await impl.delete(key);
  }
}
