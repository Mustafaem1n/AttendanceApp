// Projeksiyon modu: web'de tarayıcıyı tam ekrana alır, diğer platformlarda sistem
// çubuklarını gizler.
export 'fullscreen_io.dart' if (dart.library.js_interop) 'fullscreen_web.dart';
