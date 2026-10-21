import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Dönen QR içeriği — backend/app/services/qr_token.py ile birebir aynı algoritma.
///
///     period = floor(unix_time / 10)
///     sig    = HMAC_SHA256(session_secret, "$sessionId:$period")[:16]
///     QR     = "YKL1|$sessionId|$period|${base64url(sig)}"
abstract final class QrToken {
  static const prefix = 'YKL1';
  static const periodSeconds = 10;

  static int periodAt(double unixSeconds) => (unixSeconds / periodSeconds).floor();

  static String sign(List<int> secret, int sessionId, int period) {
    final digest = Hmac(sha256, secret).convert(utf8.encode('$sessionId:$period'));
    return base64Url.encode(digest.bytes.sublist(0, 16)).replaceAll('=', '');
  }

  static String build(List<int> secret, int sessionId, double unixSeconds) {
    final period = periodAt(unixSeconds);
    return '$prefix|$sessionId|$period|${sign(secret, sessionId, period)}';
  }

  /// Sunucunun gönderdiği base64url secret (padding'li veya padding'siz).
  static Uint8List decodeSecret(String value) => base64Url.decode(base64Url.normalize(value));

  static bool looksLikePayload(String raw) => raw.startsWith('$prefix|');
}
