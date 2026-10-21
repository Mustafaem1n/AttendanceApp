import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Geçici dizine yazar ve sistem paylaşım menüsünü açar (Dosyalar'a kaydet, e-posta, Drive…).
Future<void> deliverFile(Uint8List bytes, String filename, String mimeType, {Rect? origin}) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/$filename');
  await file.writeAsBytes(bytes, flush: true);
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: mimeType)],
      sharePositionOrigin: origin,
    ),
  );
}
