import 'package:flutter_test/flutter_test.dart';
import 'package:red_ant_driver/core/i18n/dict_auth.dart';
import 'package:red_ant_driver/core/i18n/dict_common.dart';
import 'package:red_ant_driver/core/i18n/dict_earnings.dart';
import 'package:red_ant_driver/core/i18n/dict_home.dart';
import 'package:red_ant_driver/core/i18n/dict_orders.dart';
import 'package:red_ant_driver/core/i18n/dict_profile.dart';

/// name → (Khmer, Chinese)
const _dicts = <String, (Map<String, String>, Map<String, String>)>{
  'auth': (kmAuth, zhAuth),
  'common': (kmCommon, zhCommon),
  'earnings': (kmEarnings, zhEarnings),
  'home': (kmHome, zhHome),
  'orders': (kmOrders, zhOrders),
  'profile': (kmProfile, zhProfile),
};

void main() {
  for (final MapEntry(key: name, value: (km, zh)) in _dicts.entries) {
    group('dict $name', () {
      test('km and zh have the same keys', () {
        expect(km.keys.toSet().difference(zh.keys.toSet()), isEmpty, reason: 'keys missing from zh');
        expect(zh.keys.toSet().difference(km.keys.toSet()), isEmpty, reason: 'keys missing from km');
      });

      test('no empty keys or values', () {
        for (final (lang, dict) in [('km', km), ('zh', zh)]) {
          for (final e in dict.entries) {
            expect(e.key.trim(), isNotEmpty, reason: '$lang has an empty key');
            expect(e.value.trim(), isNotEmpty, reason: '$lang "${e.key}" is empty');
          }
        }
      });

      test('placeholders like {n} are kept in translations', () {
        final ph = RegExp(r'\{(\w+)\}');
        Set<String> names(String s) => {for (final m in ph.allMatches(s)) m.group(1)!};
        for (final (lang, dict) in [('km', km), ('zh', zh)]) {
          for (final e in dict.entries) {
            expect(names(e.value), names(e.key), reason: '$lang "${e.key}"');
          }
        }
      });
    });
  }

  test('a key shared by two dictionaries has the same translation', () {
    for (final lang in [0, 1]) {
      final seen = <String, String>{};
      for (final MapEntry(key: name, value: pair) in _dicts.entries) {
        final dict = lang == 0 ? pair.$1 : pair.$2;
        for (final e in dict.entries) {
          final prev = seen[e.key];
          expect(prev == null || prev == e.value, isTrue, reason: '"${e.key}" differs in $name');
          seen[e.key] = e.value;
        }
      }
    }
  });
}
