import 'package:flutter_test/flutter_test.dart';
import 'package:yoklama/features/attendance/qr_token.dart';

void main() {
  final secret = List<int>.generate(32, (i) => i);

  test('Backend ile aynı vektör (tests/test_qr_token.py)', () {
    expect(QrToken.build(secret, 42, 1700000005.5), 'YKL1|42|340000001|FUeTpMnU82vVBmyzW7CSBw');
    expect(QrToken.sign(secret, 7, 0), 'qUQWY8OgXf3Gp6x0Go9giw');
  });

  test('5 sn periyot', () {
    expect(QrToken.periodAt(1000), 200);
    expect(QrToken.periodAt(1004.999), 200);
    expect(QrToken.periodAt(1005), 201);
    expect(QrToken.build(secret, 1, 1000), QrToken.build(secret, 1, 1004.9));
    expect(QrToken.build(secret, 1, 1000), isNot(QrToken.build(secret, 1, 1005)));
  });

  test('Secret padding olsun olmasın çözülür', () {
    expect(QrToken.decodeSecret('AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8='), secret);
    expect(QrToken.decodeSecret('AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8'), secret);
  });
}
