import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

late Directory _dir;

Future<void> init() async {
  final docs = await getApplicationDocumentsDirectory();
  _dir = Directory(p.join(docs.path, 'photos'));
  await _dir.create(recursive: true);
}

/// The key is just the file name, so it stays valid if the app's folder moves.
Future<String> save(Uint8List bytes) async {
  final name = '${DateTime.now().microsecondsSinceEpoch}.jpg';
  await restore(name, bytes);
  return name;
}

Future<void> restore(String key, Uint8List bytes) =>
    _file(key).writeAsBytes(bytes, flush: true);

ImageProvider image(String key) => FileImage(_file(key));

Future<Uint8List?> read(String key) async {
  final file = _file(key);
  return await file.exists() ? file.readAsBytes() : null;
}

Future<void> delete(String key) async {
  final file = _file(key);
  if (await file.exists()) await file.delete();
}

/// Keys can come from a backup file, so keep only the name: a key like
/// "../databases/x" must not reach outside the photo folder.
File _file(String key) => File(p.join(_dir.path, p.basename(key)));
