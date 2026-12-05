import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'file_helper.dart';

Future<PickedFileData?> pickLocalFileImpl({String accept = '*/*'}) async {
  final completer = Completer<PickedFileData?>();
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = accept;

  void onChange(web.Event event) {
    final files = input.files;
    if (files == null || files.length == 0) {
      if (!completer.isCompleted) completer.complete(null);
      return;
    }
    final file = files.item(0);
    if (file == null) {
      if (!completer.isCompleted) completer.complete(null);
      return;
    }
    final reader = web.FileReader();
    reader.onload = (web.Event _) {
      final result = reader.result;
      if (result != null && result.isA<JSArrayBuffer>()) {
        final bytes = (result as JSArrayBuffer).toDart.asUint8List();
        if (!completer.isCompleted) {
          completer.complete(
            PickedFileData(
              name: file.name,
              bytes: bytes,
              mimeType: file.type.isEmpty ? 'application/octet-stream' : file.type,
            ),
          );
        }
      } else {
        if (!completer.isCompleted) completer.complete(null);
      }
    }.toJS;
    reader.onerror = (web.Event _) {
      if (!completer.isCompleted) completer.complete(null);
    }.toJS;
    reader.readAsArrayBuffer(file);
  }

  input.onchange = onChange.toJS;
  input.click();
  return completer.future;
}

void triggerBytesDownloadImpl(Uint8List bytes, String filename) {
  final parts = <JSAny>[bytes.toJS].toJS;
  final blob = web.Blob(
    parts,
    web.BlobPropertyBag(type: 'application/octet-stream'),
  );
  final url = web.URL.createObjectURL(blob);
  final anchor = web.HTMLAnchorElement()
    ..href = url
    ..download = filename
    ..style.display = 'none';
  web.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  web.URL.revokeObjectURL(url);
}
