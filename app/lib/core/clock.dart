import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Testlerde zamanı kontrol edebilmek için.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
