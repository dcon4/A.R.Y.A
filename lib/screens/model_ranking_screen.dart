import 'dart:io';

import 'package:arya/services/api_providers.dart' as providers;
import 'package:arya/services/model_ranker.dart';
import 'package:arya/services/model_ranking_service.dart';
import 'package:arya/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

/// Shows the on-device ranking of ARYA's free models and lets the user share
/// it, save it, or put the top model to work.
class ModelRankingScreen extends StatefulWidget {
  const ModelRankingScreen({super.key});

  @override
  State<ModelRankingScreen> createState() => _ModelRankingScreenState();
}

class _ModelRankingScreenState extends State<ModelRankingScreen> {
  final _service = ModelRankingService.instance;

  RankingResult? _result;
  File? _savedFile;
  String _device = '';
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _generate();
  }

  Future<void> _generate({bool refresh = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final device = await _service.deviceName();
      final result = await _service.build(refresh: refresh);
      final file = await _service.saveReport(result.report, device);
      if (!mounted) return;
      setState(() {
        _device = device;
        _result = result;
        _savedFile = file;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not build the ranking: $e';
        _loading = false;
      });
    }
  }

  Future<void> _share() async {
    final file = _savedFile;
    if (file == null) return;
    try {
      await Share.shareXFiles(
        [XFile(file.path)],
        subject: 'ARYA model ranking',
        text: 'ARYA model ranking - $_device',
      );
    } catch (e) {
      _showSnack('Share failed: $e');
    }
  }

  Future<void> _useTop() async {
    final result = _result;
    if (result == null) return;
    final usable = result.rows.where((r) => r.accessible).toList();
    if (usable.isEmpty) {
      _showSnack('No free model is usable right now. Save a key for a '
          'provider, then build the ranking again.');
      return;
    }
    final top = usable.first;
    await providers.setSelectedProviderId(top.bestProvider);
    await providers.setModel(top.bestModelId);
    final providerName = providers.apiProviders
        .firstWhere((p) => p.id == top.bestProvider,
            orElse: () => providers.apiProviders.first)
        .name;
    _showSnack('Using ${top.name} ($providerName).');
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MyAppTheme.blackColor,
      appBar: AppBar(
        backgroundColor: MyAppTheme.blackColor,
        iconTheme: const IconThemeData(color: MyAppTheme.mainFontColor),
        title: const Text(
          'Model ranking',
          style: TextStyle(
            color: MyAppTheme.mainFontColor,
            fontFamily: 'Cera Pro',
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Rebuild ranking',
            onPressed: _loading ? null : () => _generate(refresh: true),
          ),
          IconButton(
            icon: const Icon(Icons.share),
            tooltip: 'Share report',
            onPressed: (_savedFile == null) ? null : _share,
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(MyAppTheme.mainFontColor),
        ),
      );
    }
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Text(
          _error!,
          style: const TextStyle(
            color: Colors.redAccent,
            fontFamily: 'Cera Pro',
          ),
        ),
      );
    }
    final result = _result!;
    final usable = result.rows.where((r) => r.accessible).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Text(
            '${usable.length} ready to use now, of ${result.rows.length} '
            'free models ARYA knows. Checked against every provider just '
            'now; saved to a file on the phone.',
            style: TextStyle(
              color: Colors.grey[400],
              fontFamily: 'Cera Pro',
              fontSize: 12,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: FilledButton.icon(
            onPressed: usable.isEmpty ? null : _useTop,
            icon: const Icon(Icons.check_circle_outline),
            label: Text(usable.isEmpty
                ? 'No free model is usable right now'
                : 'Use the top model: ${usable.first.name}'),
            style: FilledButton.styleFrom(
              backgroundColor: MyAppTheme.mainFontColor.withValues(alpha: 0.25),
              foregroundColor: MyAppTheme.mainFontColor,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: SelectableText(
              result.report,
              style: const TextStyle(
                color: Colors.white,
                fontFamily: 'monospace',
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
