import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Set<String> _keys(String path) {
  final map = jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
  return map.keys.where((k) => !k.startsWith('@')).toSet();
}

void main() {
  test('bg and en ARB files define the same keys', () {
    final en = _keys('lib/core/l10n/app_en.arb');
    final bg = _keys('lib/core/l10n/app_bg.arb');

    expect(en.difference(bg), isEmpty, reason: 'missing in bg');
    expect(bg.difference(en), isEmpty, reason: 'missing in en');
  });
}
