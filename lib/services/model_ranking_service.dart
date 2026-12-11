import 'dart:convert';
import 'dart:io';

import 'package:arya/services/api_providers.dart' as providers;
import 'package:arya/services/debug_logger.dart';
import 'package:arya/services/model_fetcher_service.dart';
import 'package:arya/services/model_ranker.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A provider's live state at the moment the ranking is built.
class _ProviderCheck {
  final bool hasKey;
  final bool checked;
  final Set<String> ids;
  final List<Map<String, dynamic>> live;
  final int freeCount;

  const _ProviderCheck({
    required this.hasKey,
    required this.checked,
    this.ids = const {},
    this.live = const [],
    this.freeCount = 0,
  });
}

/// Gathers ARYA's free models, asks every provider what it currently lists,
/// enriches the result from the public models.dev catalogue, and hands the
/// flat list to [ModelRanker]. Nothing here touches OpenCode or the PC.
class ModelRankingService {
  static final ModelRankingService instance = ModelRankingService._();
  ModelRankingService._();

  final _logger = DebugLogger();
  static const _deviceChannel = MethodChannel('arya.mic');
  static const _catalogueUrl = 'https://models.dev/api.json';
  static const _cacheFileName = 'models-dev-catalogue.json';
  static const Duration _cacheMaxAge = Duration(days: 7);

  /// ARYA provider id -> models.dev provider key.
  static const Map<String, String> _modelsDevKey = {
    'openrouter': 'openrouter',
    'openai': 'openai',
    'groq': 'groq',
    'deepseek': 'deepseek',
    'cerebras': 'cerebras',
    'nim': 'nvidia',
    'zen': 'opencode',
    'mistral': 'mistral',
    'venice': 'venice',
    'requesty': 'requesty',
    'kilo_code': 'kilo',
  };

  /// Providers whose model list can be read without a key.
  static const Set<String> _listsWithoutKey = {
    'nim', 'zen', 'kilo_code', 'ollama', 'venice', 'requesty', 'zenith',
  };

  /// Providers that need a saved key before a model can actually be used.
  /// Kilo Code is excluded: its anonymous free tier needs no key.
  static const Set<String> _needsKey = {
    'openrouter', 'openai', 'groq', 'deepseek', 'cerebras', 'nim', 'zen',
    'kiloworks_ai', 'ollama', 'venice', 'requesty', 'mistral', 'zenith',
  };

  /// Where to get a key for each provider.
  static const Map<String, String> _keyUrl = {
    'openrouter': 'openrouter.ai/keys',
    'openai': 'platform.openai.com/api-keys',
    'groq': 'console.groq.com/keys',
    'deepseek': 'platform.deepseek.com/api-keys',
    'cerebras': 'cloud.cerebras.ai',
    'nim': 'build.nvidia.com',
    'zen': 'opencode.ai/auth',
    'kiloworks_ai': 'cloudflare.com/ai',
    'ollama': 'ollama.com/settings/keys',
    'venice': 'venice.ai/settings/api',
    'requesty': 'app.requesty.ai/sign-up',
    'mistral': 'console.mistral.ai/keys',
    'zenith': 'zenllm.org',
  };

  /// Providers whose offerings ARYA treats as free even without a "(free)"
  /// label - Cloudflare Workers AI has a free daily allowance.
  static const Set<String> _extraFreeProviders = {'kiloworks_ai'};

  Future<RankingResult> build({bool refresh = false}) async {
    final catalogue = await _loadCatalogue(refresh: refresh);
    final checks = await _checkProviders();
    final records = _gatherRecords(catalogue, checks);
    final access = _providerAccess(checks);
    final device = await deviceName();
    final date = _dateString(DateTime.now());
    _logger.log('ModelRanking',
        'Ranking ${records.length} free entries across ${checks.length} providers');
    final result = ModelRanker.rank(
      records: records,
      deviceName: device,
      date: date,
      identity: 'ARYA on-device model ranking',
      providerLabels: {
        for (final p in providers.apiProviders) p.id: p.name,
      },
      providerAccess: access,
    );
    _logger.log('ModelRanking',
        'Ranked ${result.rows.length} distinct models, '
        '${result.rows.where((r) => r.accessible).length} ready now');
    return result;
  }

  /// Ask every provider for its current model list, in parallel.
  Future<Map<String, _ProviderCheck>> _checkProviders() async {
    final fetcher = ModelFetcherService();
    final results = <String, _ProviderCheck>{};
    final tasks = <Future<void>>[];
    for (final p in providers.apiProviders) {
      if (p.id == 'local' || p.id == 'custom') continue;
      tasks.add(() async {
        final key = await providers.getApiKeyForProvider(p.id);
        final hasKey = key.trim().isNotEmpty;
        final canCheck = hasKey || _listsWithoutKey.contains(p.id);
        if (!canCheck) {
          results[p.id] =
              _ProviderCheck(hasKey: hasKey, checked: false);
          return;
        }
        List<Map<String, dynamic>> live = const [];
        try {
          live = await _fetchList(p.id, key);
        } catch (e) {
          _logger.verbose('ModelRanking', 'List fetch failed for ${p.id}: $e');
        }
        final ids = <String>{};
        var free = 0;
        for (final m in live) {
          final id = (m['id'] ?? '').toString();
          if (id.isEmpty) continue;
          ids.add(id.toLowerCase());
          if (m['is_free'] == true) free++;
        }
        results[p.id] = _ProviderCheck(
          hasKey: hasKey,
          checked: live.isNotEmpty,
          ids: ids,
          live: live,
          freeCount: free,
        );
      }());
    }
    await Future.wait(tasks);
    return results;
  }

  Future<List<Map<String, dynamic>>> _fetchList(
      String providerId, String apiKey) {
    final f = ModelFetcherService();
    switch (providerId) {
      case 'openrouter':
        return f.fetchOpenRouterModels(apiKey);
      case 'openai':
        return f.fetchOpenAIModels(apiKey);
      case 'groq':
        return f.fetchGroqModels(apiKey);
      case 'deepseek':
        return f.fetchDeepSeekModels(apiKey);
      case 'cerebras':
        return f.fetchCerebrasModels(apiKey);
      case 'nim':
        return f.fetchNvidiaNimModels(apiKey);
      case 'kilo_code':
        return f.fetchKiloCodeModels(apiKey);
      case 'ollama':
        return f.fetchOllamaModels(apiKey);
      case 'venice':
        return f.fetchVeniceModels(apiKey);
      case 'requesty':
        return f.fetchRequestyModels(apiKey);
      case 'mistral':
        return f.fetchMistralModels(apiKey);
      case 'zenith':
        return f.fetchZenithModels(apiKey);
      default:
        // Cloudflare publishes no list, and the rest are custom.
        return Future.value(const []);
    }
  }

  bool _hasId(Set<String> ids, String id) {
    for (final candidate in [
      id,
      id.replaceAll(':free', ''),
      id.replaceAll('-free', ''),
    ]) {
      if (ids.contains(candidate.toLowerCase())) return true;
    }
    return false;
  }

  /// One free [ModelRecord] per provider offering, with its live access state,
  /// plus any free model a provider lists that ARYA's registry does not have.
  List<ModelRecord> _gatherRecords(
      Map<String, dynamic> catalogue, Map<String, _ProviderCheck> checks) {
    final records = <ModelRecord>[];
    for (final provider in providers.apiProviders) {
      if (provider.id == 'local' || provider.id == 'custom') continue;
      final check = checks[provider.id];
      final hasKey = check?.hasKey ?? false;
      final needed = _needsKey.contains(provider.id);
      final keyOk = !needed || hasKey;
      final checked = check?.checked ?? false;
      final ids = check?.ids ?? const <String>{};
      final registryIds = <String>{};

      for (final model in provider.models) {
        registryIds.add(model.id.toLowerCase());
        final entry =
            _lookupModel(catalogue, provider.id, model.id, model.label);
        if (!_isFree(provider.id, model.label, entry)) continue;
        var accessible = true;
        var note = '';
        if (!keyOk) {
          accessible = false;
          note = 'no key saved for ${provider.name}';
        } else if (provider.id == 'kiloworks_ai') {
          accessible = true;
        } else if (!checked) {
          accessible = false;
          note = 'could not check ${provider.name} just now';
        } else if (!_hasId(ids, model.id)) {
          accessible = false;
          note = 'not in ${provider.name}\u2019s current list';
        }
        records.add(_record(provider.id, model.id, model.label, entry,
            accessible, note));
      }

      if (checked && keyOk && provider.id != 'kiloworks_ai') {
        for (final live in check?.live ?? const <Map<String, dynamic>>[]) {
          final id = (live['id'] ?? '').toString();
          if (id.isEmpty || registryIds.contains(id.toLowerCase())) continue;
          if (live['is_free'] != true) continue;
          final name = (live['name'] ?? id).toString();
          final entry = _lookupModel(catalogue, provider.id, id, name);
          records.add(ModelRecord(
            provider: provider.id,
            id: id,
            name: name,
            context: (live['context_length'] as num?)?.toInt() ??
                _contextOf(entry),
            toolCall: entry?['tool_call'] as bool?,
            free: true,
            openWeights: entry?['open_weights'] as bool?,
            accessible: true,
          ));
        }
      }
    }
    return records;
  }

  ModelRecord _record(String providerId, String id, String label,
      Map<String, dynamic>? entry, bool accessible, String note) {
    final cost = entry?['cost'];
    return ModelRecord(
      provider: providerId,
      id: id,
      name: label,
      context: _contextOf(entry),
      toolCall: entry?['tool_call'] as bool?,
      free: true,
      openWeights: entry?['open_weights'] as bool?,
      costInput: (cost is Map ? (cost['input'] as num?) : null)?.toDouble() ?? 0,
      costOutput:
          (cost is Map ? (cost['output'] as num?) : null)?.toDouble() ?? 0,
      accessible: accessible,
      note: note,
    );
  }

  static int _contextOf(Map<String, dynamic>? entry) {
    final limit = entry?['limit'];
    return (limit is Map ? (limit['context'] as num?) : null)?.toInt() ?? 0;
  }

  /// One plain-language access line per provider.
  List<ProviderAccess> _providerAccess(Map<String, _ProviderCheck> checks) {
    final list = <ProviderAccess>[];
    for (final p in providers.apiProviders) {
      if (p.id == 'local' || p.id == 'custom') continue;
      final c = checks[p.id];
      final hasKey = c?.hasKey ?? false;
      final checked = c?.checked ?? false;
      final needed = _needsKey.contains(p.id);
      final free = c?.freeCount ?? 0;
      String note;
      if (p.id == 'kiloworks_ai') {
        note = hasKey
            ? 'key saved. Cloudflare publishes no model list, so this cannot be checked.'
            : 'no key saved. Get one at ${_keyUrl[p.id]}.';
      } else if (!needed) {
        note = checked
            ? 'no key needed; $free free models seen just now.'
            : 'no key needed, but its list could not be fetched just now.';
      } else if (!hasKey) {
        note = 'no key saved. Get one at ${_keyUrl[p.id] ?? p.name}.';
      } else if (!checked) {
        note = 'key saved, but the model list could not be fetched just now.';
      } else {
        note = 'key saved; $free free models seen just now.';
      }
      list.add(ProviderAccess(
        provider: p.id,
        hasKey: hasKey,
        checked: checked,
        freeCount: free,
        note: note,
      ));
    }
    return list;
  }

  Future<String> deviceName() async {
    final prefs = await SharedPreferences.getInstance();
    final override = (prefs.getString('ranking_device') ?? '').trim();
    if (override.isNotEmpty) return override;
    try {
      final model = await _deviceChannel.invokeMethod<String>('getDeviceModel');
      if (model != null && model.trim().isNotEmpty) return model.trim();
    } catch (e) {
      _logger.verbose('ModelRanking', 'Device model lookup failed: $e');
    }
    return 'Android device';
  }

  static String deviceSlug(String name) {
    final slug = name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    return slug.isEmpty ? 'device' : slug;
  }

  static String _dateString(DateTime now) {
    final y = now.year.toString().padLeft(4, '0');
    final mo = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '$y-$mo-$d';
  }

  /// Save the report next to the debug log and return the file.
  Future<File> saveReport(String report, String deviceName) async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(
        '${dir.path}/arya-model-ranking-${deviceSlug(deviceName)}-${_dateString(DateTime.now())}.txt');
    await file.writeAsString(report, flush: true);
    _logger.log('ModelRanking', 'Saved ranking report to ${file.path}');
    return file;
  }

  /// Load models.dev from the on-disk cache when fresh, else fetch it.
  Future<Map<String, dynamic>> _loadCatalogue({bool refresh = false}) async {
    final dir = await getApplicationDocumentsDirectory();
    final cache = File('${dir.path}/$_cacheFileName');
    if (!refresh && await cache.exists()) {
      final age = DateTime.now().difference((await cache.stat()).modified);
      if (age < _cacheMaxAge) {
        try {
          return jsonDecode(await cache.readAsString()) as Map<String, dynamic>;
        } catch (e) {
          _logger.error('ModelRanking', 'Catalogue cache unreadable', e);
        }
      }
    }
    try {
      _logger.log('ModelRanking', 'Fetching models.dev catalogue...');
      final resp = await http
          .get(Uri.parse(_catalogueUrl))
          .timeout(const Duration(seconds: 40));
      if (resp.statusCode == 200) {
        final parsed = jsonDecode(resp.body) as Map<String, dynamic>;
        await cache.writeAsString(resp.body, flush: true);
        _logger.log(
            'ModelRanking', 'Catalogue fetched (${resp.body.length} bytes)');
        return parsed;
      }
      _logger.error('ModelRanking', 'models.dev HTTP ${resp.statusCode}');
    } catch (e) {
      _logger.error('ModelRanking', 'models.dev fetch failed', e);
    }
    if (await cache.exists()) {
      try {
        return jsonDecode(await cache.readAsString()) as Map<String, dynamic>;
      } catch (_) {}
    }
    return const {};
  }

  /// Find a models.dev entry: exact id, then without a free suffix, then
  /// by generic group key so labels and catalogue names line up.
  Map<String, dynamic>? _lookupModel(Map<String, dynamic> catalogue,
      String providerId, String modelId, String label) {
    final key = _modelsDevKey[providerId];
    if (key == null) return null;
    final providerNode = catalogue[key];
    if (providerNode is! Map) return null;
    final models = providerNode['models'];
    if (models is! Map) return null;
    for (final candidate in [
      modelId,
      modelId.replaceAll(':free', ''),
      modelId.replaceAll('-free', ''),
    ]) {
      final hit = models[candidate];
      if (hit is Map) return Map<String, dynamic>.from(hit);
    }
    final target = ModelRanker.groupKey(label);
    for (final value in models.values) {
      if (value is Map &&
          ModelRanker.groupKey((value['name'] ?? '').toString()) == target) {
        return Map<String, dynamic>.from(value);
      }
    }
    return null;
  }

  /// Free means a "(free)" label, a listed free provider, or zero price.
  bool _isFree(String providerId, String label, Map<String, dynamic>? entry) {
    if (label.toLowerCase().contains('(free')) return true;
    if (_extraFreeProviders.contains(providerId)) return true;
    final cost = entry?['cost'];
    if (cost is Map) {
      final input = (cost['input'] as num?)?.toDouble() ?? 1;
      final output = (cost['output'] as num?)?.toDouble() ?? 1;
      if (input == 0 && output == 0) return true;
    }
    return false;
  }
}
