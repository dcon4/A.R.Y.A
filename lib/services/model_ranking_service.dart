import 'dart:convert';
import 'dart:io';

import 'package:arya/services/api_providers.dart' as providers;
import 'package:arya/services/debug_logger.dart';
import 'package:arya/services/model_ranker.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Gathers ARYA's own free models, enriches them from the public
/// models.dev catalogue, and hands the flat list to [ModelRanker].
///
/// Nothing here touches OpenCode or the PC. The catalogue is cached on
/// disk so a ranking still works offline after the first fetch.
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

  /// Providers whose offerings ARYA should treat as free even without a
  /// "(free)" label - Cloudflare Workers AI has a free daily allowance.
  static const Set<String> _extraFreeProviders = {'kiloworks_ai'};

  Future<RankingResult> build({bool refresh = false}) async {
    final catalogue = await _loadCatalogue(refresh: refresh);
    final records = _gatherRecords(catalogue);
    final device = await deviceName();
    final now = DateTime.now();
    final date = _dateString(now);
    _logger.log('ModelRanking',
        'Ranking ${records.length} free entries from ${providers.apiProviders.length} providers');
    final result = ModelRanker.rank(
      records: records,
      deviceName: device,
      date: date,
      identity: 'ARYA on-device model ranking',
      providerLabels: {
        for (final p in providers.apiProviders) p.id: p.name,
      },
    );
    _logger.log('ModelRanking',
        'Ranked ${result.rows.length} distinct models from ${result.entryCount} entries');
    return result;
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

  /// One free [ModelRecord] per provider offering ARYA's registry lists.
  List<ModelRecord> _gatherRecords(Map<String, dynamic> catalogue) {
    final records = <ModelRecord>[];
    for (final provider in providers.apiProviders) {
      if (provider.id == 'local' || provider.id == 'custom') continue;
      for (final model in provider.models) {
        final entry =
            _lookupModel(catalogue, provider.id, model.id, model.label);
        if (!_isFree(provider.id, model.label, entry)) continue;
        final limit = entry?['limit'];
        final context =
            (limit is Map ? (limit['context'] as num?) : null)?.toInt() ?? 0;
        final cost = entry?['cost'];
        var costIn = 0.0;
        var costOut = 0.0;
        if (cost is Map) {
          costIn = (cost['input'] as num?)?.toDouble() ?? 0;
          costOut = (cost['output'] as num?)?.toDouble() ?? 0;
        }
        records.add(ModelRecord(
          provider: provider.id,
          id: model.id,
          name: model.label,
          context: context,
          toolCall: entry?['tool_call'] as bool?,
          free: true,
          openWeights: entry?['open_weights'] as bool?,
          costInput: costIn,
          costOutput: costOut,
        ));
      }
    }
    return records;
  }

  /// Find a models.dev entry: exact id, then without a free suffix, then
  /// by generic group key so labels and catalogue names line up.
  Map<String, dynamic>? _lookupModel(
      Map<String, dynamic> catalogue, String providerId, String modelId,
      String label) {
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
