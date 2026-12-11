import 'package:arya/services/model_ranker.dart';
import 'package:flutter_test/flutter_test.dart';

ModelRecord rec(String provider, String id, String name, {int context = 0}) =>
    ModelRecord(provider: provider, id: id, name: name, context: context, free: true);

void main() {
  group('scoreModel', () {
    test('curated rule wins: Kimi K3.1 scores 96', () {
      final m = rec('nim', 'moonshotai/kimi-k3.1', 'Kimi K3.1 Pro');
      expect(ModelRanker.scoreModel(m), 96.0);
    });

    test('heuristic scores an unknown model deterministically', () {
      final m = rec('openrouter', 'acme/foo-8b', 'Acme Foo 8B');
      expect(ModelRanker.scoreModel(m), inInclusiveRange(46.9, 47.1));
    });
  });

  group('groupKey', () {
    test('Gemma 26B and 31B stay separate', () {
      expect(ModelRanker.groupKey('Gemma 4 26B (FREE)'),
          isNot(ModelRanker.groupKey('Gemma 4 31B (FREE)')));
    });

    test('the same model under two labels collapses', () {
      expect(ModelRanker.groupKey('Nemotron 3 Super 120B (FREE)'),
          ModelRanker.groupKey('Nemotron 3 Super 120B (free)'));
    });
  });

  group('buildRows', () {
    test('a model offered twice becomes one row with both providers', () {
      final rows = ModelRanker.buildRows([
        rec('openrouter', 'nvidia/nemotron-3-super-120b-a12b:free',
            'Nemotron 3 Super 120B (FREE)'),
        rec('requesty', 'nvidia/nemotron-3-super-120b-a12b',
            'Nemotron 3 Super 120B (free)'),
      ]);
      expect(rows.length, 1);
      expect(rows.first.providers.toSet(), {'openrouter', 'requesty'});
    });

    test('rows come back strongest first', () {
      final rows = ModelRanker.buildRows([
        rec('openrouter', 'acme/foo-8b', 'Acme Foo 8B'),
        rec('nim', 'moonshotai/kimi-k3.1', 'Kimi K3.1 Pro'),
      ]);
      expect(rows.first.name, 'Kimi K3.1 Pro');
    });
  });

  group('rank', () {
    test('the same input always produces the same report', () {
      final input = [
        rec('nim', 'moonshotai/kimi-k3.1', 'Kimi K3.1 Pro'),
        rec('openrouter', 'acme/foo-8b', 'Acme Foo 8B'),
        rec('openrouter', 'nvidia/nemotron-3-super-120b-a12b:free',
            'Nemotron 3 Super 120B (FREE)'),
      ];
      final a = ModelRanker.rank(
        records: input,
        deviceName: 'Test Phone',
        date: '2026-12-11',
        identity: 'ARYA on-device model ranking',
      );
      final b = ModelRanker.rank(
        records: input,
        deviceName: 'Test Phone',
        date: '2026-12-11',
        identity: 'ARYA on-device model ranking',
      );
      expect(a.report, b.report);
      expect(a.report, contains('Device: Test Phone'));
      expect(a.report, contains('ARYA FREE MODELS, RANKED BEST TO WORST'));
      expect(a.report, contains('1. Kimi K3.1 Pro'));
    });

    test('inaccessible rows move to the needs-a-key section', () {
      final result = ModelRanker.rank(
        records: [
          const ModelRecord(
            provider: 'nim',
            id: 'moonshotai/kimi-k3.1',
            name: 'Kimi K3.1 Pro',
            free: true,
            accessible: false,
            note: 'no key saved for NVIDIA NIM',
          ),
          rec('openrouter', 'acme/foo-8b', 'Acme Foo 8B'),
        ],
        deviceName: 'Test Phone',
        date: '2026-12-11',
      );
      expect(result.rows.firstWhere((r) => r.name == 'Kimi K3.1 Pro').accessible,
          isFalse);
      expect(result.report, contains('READY TO USE NOW'));
      expect(result.report, contains('NEEDS A KEY OR WAS NOT SEEN'));
      expect(result.report, contains('Not usable now: no key saved for NVIDIA NIM.'));
      expect(result.report, contains('1. Acme Foo 8B'));
    });
  });
}
