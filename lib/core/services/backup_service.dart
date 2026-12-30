import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import '../database/app_database.dart';
import '../photos/photo_store.dart';

class BackupException implements Exception {
  final String message;
  const BackupException(this.message);
  @override
  String toString() => message;
}

/// One zip with everything in it: the data as JSON, plus every photo.
class BackupService {
  static const _format = 1;
  static const _dataFile = 'splitsnap.json';

  static Future<Uint8List> create() async {
    final tables = await AppDatabase.instance.exportAll();
    final data = utf8.encode(jsonEncode({'format': _format, 'tables': tables}));
    final zip = Archive()..addFile(ArchiveFile.bytes(_dataFile, data));
    for (final key in _photoKeys(tables)) {
      final bytes = await PhotoStore.read(key);
      if (bytes != null) zip.addFile(ArchiveFile.bytes('photos/$key', bytes));
    }
    return ZipEncoder().encodeBytes(zip);
  }

  /// Replaces what's on this phone with [bytes]. Nothing changes if the file
  /// turns out not to be a usable backup.
  static Future<void> restore(Uint8List bytes) async {
    final Archive zip;
    final Map<String, dynamic> tables;
    try {
      zip = ZipDecoder().decodeBytes(bytes);
      final data = zip.findFile(_dataFile)!.readBytes()!;
      final json = jsonDecode(utf8.decode(data)) as Map<String, dynamic>;
      if (json['format'] != _format) {
        throw const BackupException(
            'This backup is from a newer version. Update SplitSnap first.');
      }
      tables = json['tables'] as Map<String, dynamic>;
      // SMS numbers belong to the old phone and would clash with this one's.
      for (final row in tables['payments'] as List? ?? const []) {
        (row as Map).remove('sms_id');
      }
    } on BackupException {
      rethrow;
    } catch (_) {
      throw const BackupException("That file isn't a SplitSnap backup.");
    }

    // Photos first: extra files are harmless, but missing ones aren't. Only
    // names the data refers to are written.
    for (final key in _photoKeys(tables)) {
      final photo = zip.findFile('photos/$key')?.readBytes();
      if (photo != null) await PhotoStore.restore(key, photo);
    }
    await AppDatabase.instance.importAll(tables);
  }

  static Set<String> _photoKeys(Map<String, dynamic> tables) => {
        for (final row in tables['payments'] as List? ?? const [])
          for (final column in const ['shop_photo', 'item_photo'])
            if ((row as Map)[column] case final String key) key,
      };
}
