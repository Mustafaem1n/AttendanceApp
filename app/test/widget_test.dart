import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yoklama/app.dart';
import 'package:yoklama/core/storage.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('Uygulama giriş ekranıyla açılır', (tester) async {
    SharedPreferences.setMockInitialValues({'locale': 'tr'});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: const YoklamaApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('QR ile hızlı yoklama'), findsOneWidget);
  });
}
