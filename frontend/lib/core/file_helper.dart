import 'dart:typed_data';

import 'file_helper_stub.dart'
    if (dart.library.js_interop) 'file_helper_web.dart' as impl;

class PickedFileData {
  const PickedFileData({
    required this.name,
    required this.bytes,
    required this.mimeType,
  });

  final String name;
  final Uint8List bytes;
  final String mimeType;
}

Future<PickedFileData?> pickLocalFile({String accept = 'image/*,.pdf,.txt,.bin'}) {
  return impl.pickLocalFileImpl(accept: accept);
}

void triggerBytesDownload(Uint8List bytes, String filename) {
  impl.triggerBytesDownloadImpl(bytes, filename);
}
