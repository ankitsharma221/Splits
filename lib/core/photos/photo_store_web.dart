import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/widgets.dart';

// Browsers have no app folder, so the photo itself is the key.

Future<void> init() async {}

Future<String> save(Uint8List bytes) async => base64Encode(bytes);

ImageProvider image(String key) => MemoryImage(base64Decode(key));

Future<Uint8List?> read(String key) async => base64Decode(key);

Future<void> restore(String key, Uint8List bytes) async {}

Future<void> delete(String key) async {}
