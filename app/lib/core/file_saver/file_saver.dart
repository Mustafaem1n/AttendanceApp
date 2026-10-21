import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'file_saver_io.dart' if (dart.library.js_interop) 'file_saver_web.dart' as impl;

/// Dosyayı kullanıcıya teslim eder (FR-95): mobilde paylaşım menüsü, web'de doğrudan indirme.
/// `origin`: iPad'de paylaşım menüsünün çıkacağı düğmenin konumu.
typedef FileSaver =
    Future<void> Function(Uint8List bytes, String filename, String mimeType, {Rect? origin});

final fileSaverProvider = Provider<FileSaver>((ref) => impl.deliverFile);
