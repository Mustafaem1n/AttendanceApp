import 'dart:js_interop';

import 'package:web/web.dart' as web;

Future<void> enterFullscreen() async {
  try {
    await web.document.documentElement?.requestFullscreen().toDart;
  } on Object {
    // Tarayıcı izin vermezse uygulama içi projeksiyon görünümü yine çalışır.
  }
}

Future<void> exitFullscreen() async {
  if (web.document.fullscreenElement == null) return;
  try {
    await web.document.exitFullscreen().toDart;
  } on Object {
    // yoksay
  }
}
