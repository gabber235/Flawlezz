import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Says what the Linux window says while files are dragged over it.
extension FileDrag on WidgetTester {
  static const _codec = StandardMethodCodec();

  Future<void> _tell(String method, Object? arguments) async {
    await binding.defaultBinaryMessenger.handlePlatformMessage(
      'desktop_drop',
      _codec.encodeMethodCall(MethodCall(method, arguments)),
      null,
    );
    await pump();
  }

  Future<void> dragOver([Offset at = const Offset(300, 300)]) =>
      _tell('updated', Float64List.fromList([at.dx, at.dy]));

  Future<void> dragOut() => _tell('exited', null);

  Future<void> drop(List<File> files, [Offset at = const Offset(300, 300)]) =>
      _tell('performOperation_linux', [
        [for (final file in files) '${file.absolute.uri}\r\n'].join(),
        Float64List.fromList([at.dx, at.dy]),
      ]);
}

/// A file that is gone after the test.
File scratch(String name, List<int> bytes) {
  final folder = Directory.systemTemp.createTempSync('drop');
  addTearDown(() => folder.deleteSync(recursive: true));
  return File('${folder.path}/$name')..writeAsBytesSync(bytes);
}
