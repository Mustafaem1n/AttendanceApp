import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Okutma sonucu için titreşim + ses (FR-62, FR-63).
class ScanFeedback {
  final _player = AudioPlayer();

  Future<void> success() async {
    await HapticFeedback.heavyImpact();
    await _play('sounds/success.wav');
  }

  Future<void> failure() async {
    await HapticFeedback.vibrate();
    await _play('sounds/error.wav');
  }

  Future<void> _play(String asset) async {
    try {
      await _player.stop();
      await _player.play(AssetSource(asset));
    } on Object {
      // Ses çalınamazsa (sessiz mod, web otomatik oynatma engeli) titreşim yeterli.
    }
  }

  Future<void> dispose() => _player.dispose();
}

final scanFeedbackProvider = Provider<ScanFeedback>((ref) {
  final feedback = ScanFeedback();
  ref.onDispose(feedback.dispose);
  return feedback;
});
