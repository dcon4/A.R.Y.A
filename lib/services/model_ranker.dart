/// Pure-Dart ranking of the models ARYA can use.
///
/// No Flutter and no network: hand it a flat list of [ModelRecord]s and it
/// scores each one, collapses the same model offered by several providers
/// onto a single row, and renders a plain-text report built for a screen
/// reader. The scoring table and heuristic are kept in step with the
/// OpenCode ranking tool so the two reports agree.
library;

import 'dart:math' as math;

/// One provider offering of one model.
class ModelRecord {
  final String provider; // ARYA provider id, e.g. "openrouter"
  final String id; // model id as the provider names it
  final String name; // human label shown in the picker
  final int context; // tokens; 0 means unknown
  final bool? toolCall; // null means unknown
  final bool free;
  final bool? openWeights; // null means unknown
  final double costInput;
  final double costOutput;

  /// True when ARYA can use this offering right now: a key is saved (or
  /// none is needed) and the provider still lists the model.
  final bool accessible;

  /// Short reason the offering is not usable, when [accessible] is false.
  final String note;

  const ModelRecord({
    required this.provider,
    required this.id,
    required this.name,
    this.context = 0,
    this.toolCall,
    this.free = false,
    this.openWeights,
    this.costInput = 0,
    this.costOutput = 0,
    this.accessible = true,
    this.note = '',
  });
}

/// One line of the ranking: a distinct model, however many providers offer it.
class RankedModel {
  final String name;
  final List<String> providers;
  final String bestProvider;
  final String bestModelId;
  final double score;
  final int context;
  final double params; // billions, 0 when unknown
  final bool? openWeights;

  /// True when at least one provider offering this model is usable now.
  final bool accessible;

  /// Why it is not usable, when [accessible] is false.
  final String missingNote;

  const RankedModel({
    required this.name,
    required this.providers,
    required this.bestProvider,
    required this.bestModelId,
    required this.score,
    required this.context,
    required this.params,
    required this.openWeights,
    this.accessible = true,
    this.missingNote = '',
  });
}

/// One provider's live access state: whether a key is saved and whether its
/// model list answered when the ranking was built.
class ProviderAccess {
  final String provider;
  final bool hasKey;
  final bool checked;
  final int freeCount;

  /// Short, already-plain-language line for the report.
  final String note;

  const ProviderAccess({
    required this.provider,
    required this.hasKey,
    required this.checked,
    required this.freeCount,
    this.note = '',
  });
}

class RankingResult {
  final List<RankedModel> rows;
  final int entryCount;
  final String report;

  const RankingResult({
    required this.rows,
    required this.entryCount,
    required this.report,
  });
}

class _Group {
  final Map<String, int> names = {};
  final Set<String> providers = {};
  final List<ModelRecord> members = [];
}

class ModelRanker {
  ModelRanker._();

  /// Curated quality scores for known models. First matching rule wins;
  /// a rule is a set of substrings that must all appear in the haystack.
  static const List<(List<String>, int)> curated = [
    (['kimi', 'k3.1'], 96),
    (['deepseek', 'v4.1', 'flash'], 92),
    (['glm', '5.3', 'flash'], 90),
    (['hy4', 'flash'], 87),
    (['inkling', '2', 'small'], 85),
    (['minimax', 'm3.1'], 84),
    (['step', '5'], 83),
    (['mimo', 'v2.6', 'flash'], 81),
    (['mistral', 'large', '4'], 80),
    (['mimo', 'v2.5'], 77),
    (['muse', 'ember'], 76),
    (['gemini', '3.8'], 75),
    (['gemini', '3.6'], 73),
    (['nemotron', '3.5', 'super', 'vl'], 62),
    (['nemotron', 'ultra'], 60),
    (['flint', '1.1'], 58),
    (['flint', 'latest'], 57),
    (['scaledown', 'toolcall'], 56),
    (['subq', 'savant'], 55),
    (['glm', '4.7'], 52),
    (['glm', '4.6v'], 51),
    (['glm', '4.5'], 50),
    (['laguna', 'xs'], 49),
    (['gemma', '4', '31b'], 48),
    (['nemotron', '3.5', 'lightning'], 40),
    (['nemotron', 'nano', 'omni'], 38),
    (['gemma', '4', '26b'], 36),
    (['gemini', '3.5', 'lite'], 34),
    (['gemini', 'flash', 'lite', 'latest'], 33),
    (['gemini', '2.5', 'lite'], 30),
    (['agnes', '3.0'], 30),
    (['agnes', '2.5'], 28),
    (['beam'], 27),
    (['seaglass'], 26),
    (['tidepool'], 25),
    (['iceman'], 24),
    (['lfm', '1.7b'], 20),
  ];

  /// Family base scores used when no curated rule matches.
  static const List<(String, int)> familyBase = [
    ('kimi', 80),
    ('deepseek', 74),
    ('glm', 72),
    ('gemini', 74),
    ('gemma', 52),
    ('nemotron', 55),
    ('mimo', 70),
    ('mistral', 68),
    ('minimax', 72),
    ('hy4', 76),
    ('inkling', 74),
    ('step', 72),
    ('muse', 66),
    ('flint', 56),
    ('qwen', 64),
    ('claude', 84),
    ('gpt', 84),
    ('grok', 80),
    ('o3', 78),
    ('liquid', 30),
    ('agnes', 30),
    ('beam', 30),
    ('laguna', 52),
    ('toolcall', 56),
    ('savant', 55),
  ];

  static const List<(String, int)> _keywordDeltas = [
    ('opus', 8),
    ('ultra', 7),
    ('large', 6),
    ('pro', 4),
    ('thinking', 4),
    ('reasoning', 4),
    ('flash', -8),
    ('lite', -9),
    ('nano', -8),
    ('mini', -8),
    ('small', -5),
    ('xs', -6),
    ('preview', -6),
    ('alpha', -8),
    ('latest', -4),
  ];

  /// (lower score bound, tier heading). Kept identical to the OpenCode tool.
  static const List<(double, String)> tiers = [
    (85.0, 'TIER 1. TOP-TIER FREE MODELS'),
    (75.0, 'TIER 2. STRONG MID-TO-HIGH TIER'),
    (50.0, 'TIER 3. OLDER OR SMALLER CAPABLE MODELS'),
    (35.0, 'TIER 4. SMALL, LITE, AND HIGH-SPEED MODELS'),
    (0.0, 'TIER 5. EXPERIMENTAL AND VERY SMALL MODELS'),
  ];

  static const Set<String> _vendors = {
    'nvidia', 'google', 'meta', 'minimax', 'minimaxai', 'moonshotai',
    'moonshot', 'mistralai', 'mistral', 'z-ai', 'zai', 'poolside',
    'stepfun-ai', 'stepfun', 'thinkingmachines', 'liquid', 'recursive',
    'scaledown', 'tencent', 'openai', 'anthropic', 'xai', 'deepseek',
    'alibaba', 'qwen', 'microsoft', 'amazon',
  };

  static final RegExp _tailOk =
      RegExp(r'^(free|it|instruct|chat|hf|gguf|preview)$');
  static final RegExp _sizeTail = RegExp(r'^(\d+(\.\d+)?b|a\d+b)$');
  static const Set<String> _sizeIsIdentity = {'gemma'};

  /// Lowercase provider id, model id and name joined for substring matching.
  static String haystack(ModelRecord m) =>
      '${m.provider} ${m.id} ${m.name}'.toLowerCase();

  /// The largest "Nb" or "Nt" figure in [text], in billions (0 if none).
  static double dominantParams(String text) {
    final low = text.toLowerCase();
    final trillions = RegExp(r'(\d+(?:\.\d+)?)\s*t\b')
        .allMatches(low)
        .map((m) => double.parse(m.group(1)!))
        .toList();
    if (trillions.isNotEmpty) {
      return trillions.reduce(math.max) * 1000.0;
    }
    final billions = RegExp(r'(\d+(?:\.\d+)?)\s*b\b')
        .allMatches(low)
        .map((m) => double.parse(m.group(1)!))
        .toList();
    if (billions.isNotEmpty) return billions.reduce(math.max);
    return 0.0;
  }

  /// Score one offering: the curated table first, else the heuristic.
  static double scoreModel(ModelRecord m) {
    final hay = haystack(m);
    for (final rule in curated) {
      if (rule.$1.every(hay.contains)) return rule.$2.toDouble();
    }
    var score = 45.0;
    for (final fam in familyBase) {
      if (hay.contains(fam.$1)) {
        score = fam.$2.toDouble();
        break;
      }
    }
    final params = dominantParams(hay);
    if (params > 0) {
      score += math.min(16.0, math.max(0.0, math.pow(params, 0.33).toDouble()));
    }
    for (final kw in _keywordDeltas) {
      if (hay.contains(kw.$1)) score += kw.$2;
    }
    if (m.context > 0) {
      final bits = m.context.toRadixString(2).length;
      score += math.min(5.0, math.max(0.0, (bits - 17) * 0.8));
    }
    if (m.provider == 'nim' || m.provider == 'zen') score += 2;
    if (m.provider == 'agnes' || m.provider == 'ollama-cloud') score -= 3;
    return math.max(8.0, math.min(95.0, score));
  }

  static String qualityPhrase(double score) {
    if (score >= 85) return 'Top-tier free model.';
    if (score >= 75) return 'Strong mid-to-high tier.';
    if (score >= 60) return 'Capable general or mid tier.';
    if (score >= 45) return 'Useful but older or smaller.';
    if (score >= 30) return 'Small or high-speed; limited quality.';
    return 'Experimental or very small; low confidence.';
  }

  static List<String> _normTokens(String name) {
    final tokens = name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9.]+'), ' ')
        .trim()
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();
    while (tokens.isNotEmpty &&
        _vendors.contains(tokens.first.replaceAll(RegExp(r':+$'), ''))) {
      tokens.removeAt(0);
    }
    return tokens;
  }

  /// Group key: the same model under different names collapses together.
  static String groupKey(String name) {
    final tokens = _normTokens(name);
    while (tokens.isNotEmpty && _tailOk.hasMatch(tokens.last)) {
      tokens.removeLast();
    }
    if (tokens.isNotEmpty && !_sizeIsIdentity.contains(tokens.first)) {
      while (tokens.length > 1 && _sizeTail.hasMatch(tokens.last)) {
        tokens.removeLast();
      }
    }
    final joined = tokens.join();
    if (joined.isNotEmpty) return joined;
    return name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '');
  }

  static String _titleCase(String value) {
    return value
        .split(' ')
        .where((w) => w.isNotEmpty)
        .map((w) => w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }

  static String providerLabel(String pid, Map<String, String> labels) {
    final known = labels[pid];
    if (known != null && known.isNotEmpty) return known;
    return _titleCase(pid.replaceAll('-', ' '));
  }

  static String formatContext(int n) {
    if (n <= 0) return 'unknown context';
    if (n >= 1048576) {
      final m = (n / 1048576).toStringAsFixed(2).replaceAll('.00', '');
      return '${m}M context';
    }
    return '${(n / 1000).round()}k context';
  }

  /// Collapse records into rows, best first.
  static List<RankedModel> buildRows(List<ModelRecord> records) {
    final groups = <String, _Group>{};
    for (final m in records) {
      final g = groups.putIfAbsent(groupKey(m.name), () => _Group());
      g.names[m.name] = (g.names[m.name] ?? 0) + 1;
      g.providers.add(m.provider);
      g.members.add(m);
    }
    final rows = <RankedModel>[];
    for (final g in groups.values) {
      var rep = g.names.keys.first;
      for (final n in g.names.keys) {
        if (n.length < rep.length) rep = n;
      }
      ModelRecord? best;
      var bestScore = -1.0;
      ModelRecord? usable;
      var usableScore = -1.0;
      for (final m in g.members) {
        final s = scoreModel(m);
        if (best == null || s > bestScore) {
          best = m;
          bestScore = s;
        }
        if (m.accessible && (usable == null || s > usableScore)) {
          usable = m;
          usableScore = s;
        }
      }
      final b = best!;
      final chosen = usable ?? b;
      rows.add(RankedModel(
        name: rep,
        providers: g.providers.toList(),
        bestProvider: chosen.provider,
        bestModelId: chosen.id,
        score: bestScore,
        context: b.context,
        params: dominantParams(b.name),
        openWeights: b.openWeights,
        accessible: usable != null,
        missingNote: usable != null ? '' : (b.note.isEmpty ? 'not available right now' : b.note),
      ));
    }
    rows.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return rows;
  }

  static String _providers(Set<String> providers, Map<String, String> labels) {
    final names = providers.map((p) => providerLabel(p, labels)).toList()
      ..sort();
    return names.join(', ');
  }

  /// Rank [records] and render the plain-text report.
  static RankingResult rank({
    required List<ModelRecord> records,
    required String deviceName,
    required String date,
    String identity = '',
    Map<String, String> providerLabels = const {},
    List<ProviderAccess> providerAccess = const [],
  }) {
    final rows = buildRows(records);
    final report = render(
      rows: rows,
      entryCount: records.length,
      deviceName: deviceName,
      date: date,
      identity: identity,
      providerLabels: providerLabels,
      providerAccess: providerAccess,
    );
    return RankingResult(
        rows: rows, entryCount: records.length, report: report);
  }

  static const Map<String, String> _freeLimitNotes = {
    'openrouter': "- OpenRouter ':free' models: rate-limited, often by requests per hour.",
    'nim': '- NVIDIA NIM: free developer credits are typically one-time, not a permanent unlimited tier.',
    'zen': '- OpenCode Zen: free models with their own fair-use caps.',
    'groq': '- Groq: free developer tier with per-minute and per-day request caps.',
    'mistral': '- Mistral: free tier is rate limited; data may be used for improvement.',
    'requesty': '- Requesty: aggregator free tier; caps and stability can change.',
    'venice': '- Venice.ai: free trial credits that can expire or change.',
    'kiloworks_ai': '- Cloudflare Workers AI: daily free allowance, then billed.',
    'kilo_code': '- Kilo Code: aggregator free tier; caps and stability can change.',
    'zenith': '- Zenith: prepaid micro-credit reseller; stability can change.',
    'ollama': '- Ollama Cloud: hosted free tier with caps.',
  };

  /// Render the ranked [rows] as a screen-reader-friendly report.
  static String render({
    required List<RankedModel> rows,
    required int entryCount,
    required String deviceName,
    required String date,
    String identity = '',
    Map<String, String> providerLabels = const {},
    List<ProviderAccess> providerAccess = const [],
  }) {
    final lines = <String>[];
    void add(String s) => lines.add(s);
    final nModels = rows.length;
    final ready = rows.where((r) => r.accessible).toList();
    final locked = rows.where((r) => !r.accessible).toList();

    if (identity.isNotEmpty) {
      add(identity);
      add('');
    }
    add('ARYA FREE MODELS, RANKED BEST TO WORST');
    add('Date: $date (generated on the phone by ARYA)');
    add('Device: $deviceName');
    add('');
    add('___');
    add('');
    add('WHAT THIS REPORT COVERS');
    add('___');
    add('');
    add('Every free model ARYA knows about, checked against the live model lists of');
    add('each provider when this report was built, then ranked from strongest to weakest.');
    add('');
    add('Counted: $entryCount provider entries, which collapse to $nModels distinct models.');
    add('Ready to use now: ${ready.length}. Needing a key or missing from the provider: ${locked.length}.');
    add('Where a model is offered through more than one service, the services are listed together.');
    add('');
    add('Ranking is deterministic. Well-documented models use a curated quality table; any newer');
    add('model is scored by a family, size and keyword heuristic and slotted in automatically.');
    add('');
    add('___');
    add('');
    add('TERMS USED IN THIS REPORT');
    add('___');
    add('');
    add('- Context window: how much text a model can read at once. Bigger is better for long files.');
    add('- Tool-calling: the ability to call tools (edit files, run commands). Needed for agents.');
    add('- MoE (mixture of experts): a large model that only uses part of itself per answer.');
    add('- Open weight: the model can be downloaded and self-hosted; proprietary is API-only.');
    add('- Free: zero list price and not gated behind a subscription. Rate limits still apply.');
    add('');
    add('___');
    add('');
    if (providerAccess.isNotEmpty) {
      add('YOUR ACCESS TO EACH PROVIDER');
      add('___');
      add('');
      for (final a in providerAccess) {
        final label = providerLabel(a.provider, providerLabels);
        if (a.note.isNotEmpty) {
          add('- $label: ${a.note}');
        } else if (a.hasKey && a.checked) {
          add('- $label: ready; ${a.freeCount} free models seen just now.');
        } else if (!a.hasKey && a.checked) {
          add('- $label: no key saved; ${a.freeCount} free models seen, but a key is needed to use them.');
        } else {
          add('- $label: could not be checked just now.');
        }
      }
      add('');
      add('___');
      add('');
    }

    void renderRow(int number, RankedModel r, {required bool withNote}) {
      add('$number. ${r.name} - ${_providers(r.providers.toSet(), providerLabels)}');
      var detail = formatContext(r.context);
      if (r.params > 0) detail += ', ~${r.params.toStringAsFixed(0)}B';
      if (r.openWeights == true) {
        detail += ', open-weight';
      } else if (r.openWeights == false) {
        detail += ', proprietary';
      }
      add('   $detail. ${qualityPhrase(r.score)}');
      if (withNote && r.missingNote.isNotEmpty) {
        add('   Not usable now: ${r.missingNote}.');
      }
      add('');
    }

    add('READY TO USE NOW, RANKED BEST TO WORST');
    add('___');
    add('');
    if (ready.isEmpty) {
      add('No free model is usable right now. Save an API key for one of the');
      add('providers above, then build the ranking again.');
      add('');
    } else {
      var idx = 0;
      String? activeTier;
      for (final r in ready) {
        final tier = tiers.firstWhere((t) => r.score >= t.$1).$2;
        if (tier != activeTier) {
          activeTier = tier;
          add(tier);
          add('');
        }
        idx++;
        renderRow(idx, r, withNote: false);
      }
    }

    add('___');
    add('');
    add('NEEDS A KEY OR WAS NOT SEEN JUST NOW');
    add('___');
    add('');
    if (locked.isEmpty) {
      add('Everything above is ready now; nothing is missing.');
      add('');
    } else {
      var idx = 0;
      for (final r in locked) {
        idx++;
        renderRow(idx, r, withNote: true);
      }
    }

    final present = <String>{};
    for (final r in rows) {
      present.addAll(r.providers);
    }
    final sortedPresent = present.toList()..sort();
    add('___');
    add('');
    add('FREE ACCESS AND ITS REAL LIMITS');
    add('___');
    add('');
    add('"Free" in the catalogue does not mean unlimited. The main limits to expect:');
    add('');
    for (final pid in sortedPresent) {
      final note = _freeLimitNotes[pid];
      if (note != null) add(note);
    }
    add('');
    add('___');
    add('');
    add('METHODOLOGY AND SOURCES');
    add('___');
    add('');
    add('- Inventory: ARYA\'s own provider registry, enriched with the public models.dev catalogue');
    add('  (context, price, tool-calling, open weights). No PC or OpenCode server was contacted.');
    add('- Scores: curated table for known models, heuristic family, size and keyword scoring for');
    add('  newer models. No model was run; this is a quality ranking, not a live benchmark.');
    add('- Confidence: high for curated models, lower for heuristic or experimental ones.');
    add('');
    add('___');
    add('');
    add('QUICK PICKS');
    add('___');
    add('');
    if (ready.isNotEmpty) {
      final top = ready.first;
      add('- Best overall: ${top.name} (${_providers(top.providers.toSet(), providerLabels)}).');
      final open = ready.firstWhere((r) => r.openWeights == true,
          orElse: () => top);
      if (open.openWeights == true) {
        add('- Best open-weight: ${open.name} (${_providers(open.providers.toSet(), providerLabels)}).');
      }
      final longest = [...ready]
        ..sort((a, b) => b.context.compareTo(a.context));
      add('- Longest context: '
          '${longest.take(3).map((r) => r.name).join('; ')}.');
      final fastest = ready
          .where((r) => ['lightning', 'nano', 'lite', 'small']
              .any((w) => r.name.toLowerCase().contains(w)))
          .take(3)
          .map((r) => r.name)
          .toList();
      if (fastest.isNotEmpty) {
        add('- Fastest / lightest: ${fastest.join('; ')}.');
      }
      final avoid = ready.length <= 3
          ? ready.map((r) => r.name).toList()
          : ready.sublist(ready.length - 3).map((r) => r.name).toList();
      add('- Avoid for important work: ${avoid.join('; ')}.');
    } else {
      add('- Nothing is ready to use right now; save a key and build the ranking again.');
    }
    add('');
    return '${lines.join('\n')}\n';
  }
}
