import 'package:flutter/services.dart';

Future<void> enterFullscreen() => SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

Future<void> exitFullscreen() => SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
