import 'dart:typed_data';

import 'file_helper.dart';

Future<PickedFileData?> pickLocalFileImpl({String accept = '*/*'}) async {
  return null;
}

void triggerBytesDownloadImpl(Uint8List bytes, String filename) {
  // No-op in non-web test environments.
}
