import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Loads the app's own fonts. The default test font is far wider, so layout
/// checks would mean nothing with it.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final (family, files) in const [
    ('Bricolage', ['BricolageGrotesque-Bold', 'BricolageGrotesque-ExtraBold']),
    ('Figtree', ['Figtree-Regular', 'Figtree-SemiBold', 'Figtree-Bold']),
  ]) {
    final loader = FontLoader(family);
    for (final file in files) {
      loader.addFont(File('assets/fonts/$file.ttf')
          .readAsBytes()
          .then((b) => ByteData.sublistView(b)));
    }
    await loader.load();
  }
  await testMain();
}
