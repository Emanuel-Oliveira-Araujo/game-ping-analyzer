import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'models/network_models.dart';
import 'services/dns_service.dart';
import 'services/optimizer_service.dart';
import 'services/ping_service.dart';

void main() {
  runApp(const LolPingAnalyzerApp());
}

class LolPingAnalyzerApp extends StatelessWidget {
  const LolPingAnalyzerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Game Ping Analyzer',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF050811),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF4F8CFF),
          secondary: Color(0xFF9B5CFF),
          surface: Color(0xFF0D1322),
        ),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final PingService _pingService = PingService();
  final DnsService _dnsService = DnsService();
  final OptimizerService _optimizerService = OptimizerService();

  GameProfile _selectedGame = PingService.games.first;
  int _selectedNav = 0; // 0: Painel, 1: Jogos, 2: Servidores, 3: DNS, 4: Otimização
  bool _isRunning = false;
  bool _isApplyingDns = false;
  bool _isOptimizing = false;
  bool _isCleaningRam = false;
  bool _gameModeActive = false;
  bool _isTracing = false;
  List<TraceHop> _traceHops = [];
  String? _appliedDnsIp;
  String _statusText = 'Pronto para analisar sua rota e DNS em tempo real.';

  final Map<String, List<PingResult>> _resultsByGame = {};
  final List<DnsProvider> _customDnsProviders = [];
  List<DnsResult> _dnsResults = [];
  List<String> _recommendations = [];

  List<DnsProvider> get _allDnsProviders => [
        ...DnsService.providers,
        ..._customDnsProviders,
      ];

  List<PingResult> get _currentServerResults =>
      _resultsByGame[_selectedGame.id] ?? [];

  Future<void> _runFullAnalysis() async {
    if (_isRunning) return;

    final targetGame = _selectedGame;
    setState(() {
      _isRunning = true;
      _resultsByGame[targetGame.id] = [];
      _recommendations = [];
      _statusText = 'Medindo servidores de ${targetGame.name}...';
    });

    final serverResults = <PingResult>[];
    for (final server in targetGame.servers) {
      if (!mounted) return;
      setState(() {
        _statusText = '${targetGame.shortName} • testando ${server.name}...';
      });
      final result = await _pingService.measureServer(server);
      serverResults.add(result);
      serverResults.sort((a, b) {
        final avgA = a.avgMs ?? 99999;
        final avgB = b.avgMs ?? 99999;
        return avgA.compareTo(avgB);
      });
      if (!mounted) return;
      setState(() {
        _resultsByGame[targetGame.id] = List<PingResult>.from(serverResults);
      });
    }

    if (!mounted) return;
    final allDns = _allDnsProviders;
    setState(() {
      _statusText = 'Testando ${allDns.length} servidores DNS em paralelo...';
    });
    final dnsResults = await Future.wait(
      allDns.map((p) => _dnsService.benchmarkProvider(p)),
    );
    dnsResults.sort((a, b) {
      final avgA = a.avgMs ?? 99999;
      final avgB = b.avgMs ?? 99999;
      return avgA.compareTo(avgB);
    });
    if (!mounted) return;
    setState(() {
      _dnsResults = List<DnsResult>.from(dnsResults);
    });

    final bestServer = serverResults.isNotEmpty ? serverResults.first : null;
    final bestDns = dnsResults.isNotEmpty ? dnsResults.first : null;
    final tips =
        _pingService.buildRecommendations(targetGame, bestServer, bestDns);

    if (!mounted) return;
    setState(() {
      _recommendations = tips;
      _isRunning = false;
      _statusText = 'Análise de ${targetGame.name} concluída!';
    });
  }

  void _selectGame(GameProfile game) {
    if (_isRunning) return;
    final results = _resultsByGame[game.id] ?? [];
    final bestServer = results.isNotEmpty ? results.first : null;
    final bestDns = _dnsResults.isNotEmpty ? _dnsResults.first : null;

    setState(() {
      _selectedGame = game;
      _recommendations = results.isNotEmpty
          ? _pingService.buildRecommendations(game, bestServer, bestDns)
          : [];
      _statusText = results.isNotEmpty
          ? 'Última análise de ${game.name} carregada.'
          : 'Clique em Analisar para medir ${game.name}.';
    });
  }

  Future<void> _applyDns(DnsProvider provider) async {
    if (_isApplyingDns) return;
    setState(() => _isApplyingDns = true);
    final res = await _dnsService.applyDnsWindows(provider);
    if (!mounted) return;
    setState(() {
      _isApplyingDns = false;
      if (res.success) {
        _appliedDnsIp = provider.primaryIp;
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(res.message),
        backgroundColor:
            res.success ? const Color(0xFF0A8F84) : const Color(0xFFB71C1C),
      ),
    );
  }

  Future<void> _resetDns() async {
    if (_isApplyingDns) return;
    setState(() => _isApplyingDns = true);
    final res = await _dnsService.resetDnsWindows();
    if (!mounted) return;
    setState(() {
      _isApplyingDns = false;
      if (res.success) {
        _appliedDnsIp = null;
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(res.message),
        backgroundColor:
            res.success ? const Color(0xFF0A8F84) : const Color(0xFFB71C1C),
      ),
    );
  }

  int _computeQualityScore(PingResult? best) {
    if (best == null || best.avgMs == null) return 0;
    final pingPenalty = ((best.avgMs! - 15) * 0.55).clamp(0, 65);
    final jitterPenalty = ((best.jitterMs ?? 0) * 1.2).clamp(0, 20);
    final lossPenalty = (best.packetLossPercent * 1.5).clamp(0, 40);
    return (100 - pingPenalty - jitterPenalty - lossPenalty).round().clamp(5, 99);
  }

  String _formattedTime() {
    final now = DateTime.now();
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final results = _currentServerResults;
    final bestServer = results.isNotEmpty ? results.first : null;
    final bestDns = _dnsResults.isNotEmpty ? _dnsResults.first : null;

    return Scaffold(
      backgroundColor: const Color(0xFF050811),
      body: Stack(
        children: [
          // Brilho azul cobalto no canto superior direito (igual à referência)
          Positioned(
            top: -120,
            right: -90,
            child: Container(
              width: 420,
              height: 420,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFF2563EB).withValues(alpha: 0.34),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          // Brilho âmbar/laranja quente na lateral direita (igual à referência)
          Positioned(
            top: 220,
            right: -130,
            child: Container(
              width: 380,
              height: 460,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFFEA580C).withValues(alpha: 0.28),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          // Brilho sutil índigo no canto inferior esquerdo
          Positioned(
            bottom: -140,
            left: -80,
            child: Container(
              width: 340,
              height: 340,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFF4F46E5).withValues(alpha: 0.18),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  _buildLeftRail(),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      children: [
                        Expanded(
                          child: _buildMainContent(
                              results, bestServer, bestDns),
                        ),
                        const SizedBox(height: 12),
                        _buildDonationFooter(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLeftRail() {
    final items = [
      (Icons.home_rounded, 'Painel'),
      (Icons.sports_esports_rounded, 'Jogos'),
      (Icons.dns_rounded, 'Servidores'),
      (Icons.router_rounded, 'DNS'),
      (Icons.auto_fix_high_rounded, 'Otimizar'),
    ];

    return Container(
      width: 66,
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF0A101E).withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        children: [
          ...List.generate(items.length, (i) {
            final active = _selectedNav == i;
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Tooltip(
                message: items[i].$2,
                child: InkWell(
                  onTap: () => setState(() => _selectedNav = i),
                  borderRadius: BorderRadius.circular(14),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: active
                          ? const LinearGradient(
                              colors: [Color(0xFF3B82F6), Color(0xFF2563EB)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            )
                          : null,
                      boxShadow: active
                          ? [
                              BoxShadow(
                                color: const Color(0xFF3B82F6)
                                    .withValues(alpha: 0.45),
                                blurRadius: 14,
                              ),
                            ]
                          : null,
                    ),
                    child: Icon(
                      items[i].$1,
                      size: 21,
                      color: active ? Colors.white : Colors.white54,
                    ),
                  ),
                ),
              ),
            );
          }),
          const Spacer(),
          RotatedBox(
            quarterTurns: 3,
            child: Text(
              'Emanuel - Troll ²',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                letterSpacing: 1.2,
                color: Colors.white.withValues(alpha: 0.45),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [Color(0xFF3B82F6), Color(0xFF9333EA)],
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF3B82F6).withValues(alpha: 0.35),
                  blurRadius: 10,
                ),
              ],
            ),
            child: const Icon(Icons.radar, size: 18, color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _buildMainContent(
    List<PingResult> results,
    PingResult? bestServer,
    DnsResult? bestDns,
  ) {
    if (_selectedNav == 1) {
      return _buildFullGamesPage();
    }
    if (_selectedNav == 2) {
      return _buildFullServersPage(results);
    }
    if (_selectedNav == 3) {
      return _buildFullDnsPage();
    }
    if (_selectedNav == 4) {
      return _buildFullTipsPage();
    }

    // Painel Bento Futurista (baseado na imagem de referência)
    final score = _computeQualityScore(bestServer);
    final sparkSamples = bestServer != null && bestServer.samplesMs.isNotEmpty
        ? bestServer.samplesMs.map((e) => e.toDouble()).toList()
        : [28.0, 24.0, 31.0, 22.0, 19.0, 25.0, 21.0];

    return SingleChildScrollView(
      child: Column(
        children: [
          // Linha 1: Card Boas-vindas + Sparkline Neon (esq) | Melhor Ping (dir)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 6,
                child: _bentoCard(
                  height: 175,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.asset(
                              _selectedGame.iconAsset,
                              width: 36,
                              height: 36,
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Game Ping Analyzer',
                                  style: TextStyle(
                                    color: Colors.white60,
                                    fontSize: 11,
                                  ),
                                ),
                                Text(
                                  _selectedGame.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.08)),
                            ),
                            child: Text(
                              _formattedTime(),
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.white70,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _statusText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white54, fontSize: 12),
                      ),
                      const Spacer(),
                      SizedBox(
                        height: 62,
                        width: double.infinity,
                        child: CustomPaint(
                          painter: _NeonSparklinePainter(sparkSamples),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                flex: 4,
                child: _bentoCard(
                  height: 175,
                  tint: const Color(0xFF1D4ED8).withValues(alpha: 0.14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        bestServer?.server.name ?? 'Servidor Ideal',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        bestServer?.server.city ?? 'Aguardando teste',
                        style: const TextStyle(
                            color: Colors.white54, fontSize: 12),
                      ),
                      const Spacer(),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Icon(
                            Icons.bolt_rounded,
                            color: bestServer != null
                                ? const Color(0xFF38BDF8)
                                : Colors.white38,
                            size: 32,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            bestServer?.avgMs != null
                                ? '${bestServer!.avgMs!.toStringAsFixed(0)} ms'
                                : '-- ms',
                            style: const TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.w800,
                              height: 1.0,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        bestServer?.minMs != null
                            ? 'Min: ${bestServer!.minMs} ms   •   Max: ${bestServer.maxMs} ms'
                            : 'Jitter: -- ms   •   Perda: --%',
                        style: const TextStyle(
                            color: Colors.white60, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Linha 2: Qualidade da Conexão (Anel Azul/Roxo) | Botão Analisar (Anel Laranja)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 6,
                child: _bentoCard(
                  height: 192,
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Qualidade da Rota',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Colors.white70,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              bestServer != null ? '$score%' : '--%',
                              style: const TextStyle(
                                fontSize: 34,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              bestServer?.qualityLabel ?? 'Pronto para medir',
                              style: const TextStyle(
                                color: Color(0xFF60A5FA),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const Spacer(),
                            Row(
                              children: [
                                _miniMetric(
                                  'Servidores',
                                  '${results.length}/${_selectedGame.servers.length}',
                                ),
                                const SizedBox(width: 24),
                                _miniMetric(
                                  'Perda',
                                  bestServer != null
                                      ? '${bestServer.packetLossPercent.toStringAsFixed(0)}%'
                                      : '0%',
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: 112,
                        height: 112,
                        child: CustomPaint(
                          painter: _GlowRingPainter(
                            progress: bestServer != null ? score / 100.0 : 0.78,
                            colors: const [
                              Color(0xFF38BDF8),
                              Color(0xFF6366F1),
                              Color(0xFFA855F7),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                flex: 4,
                child: _bentoCard(
                  height: 192,
                  tint: const Color(0xFFEA580C).withValues(alpha: 0.12),
                  child: Column(
                    children: [
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Scanner de Ping',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.white70,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        width: 86,
                        height: 86,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            CustomPaint(
                              size: const Size(86, 86),
                              painter: _GlowRingPainter(
                                progress: _isRunning ? 0.65 : 0.82,
                                colors: const [
                                  Color(0xFFFDE68A),
                                  Color(0xFFFB923C),
                                  Color(0xFFEA580C),
                                ],
                                strokeWidth: 7,
                              ),
                            ),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _isRunning
                                      ? '...'
                                      : (bestServer?.avgMs != null
                                          ? '${bestServer!.avgMs!.toStringAsFixed(0)}ms'
                                          : _selectedGame.shortName),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16,
                                  ),
                                ),
                                Text(
                                  _isRunning ? 'Medindo' : 'Ativo',
                                  style: const TextStyle(
                                    color: Colors.white54,
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      SizedBox(
                        width: 130,
                        height: 34,
                        child: ElevatedButton.icon(
                          onPressed: _isRunning ? null : _runFullAnalysis,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF3B4876),
                            foregroundColor: Colors.white,
                            padding: EdgeInsets.zero,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          icon: _isRunning
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.play_arrow_rounded, size: 18),
                          label: Text(
                            _isRunning ? 'Testando' : 'Analisar',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Linha 3: Gráfico de Barras Neon (Servidores) | Grade de Jogos com Ícones (Shortcuts)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 6,
                child: _bentoCard(
                  height: 208,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Latência por Região (${_selectedGame.shortName})',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.white70,
                            ),
                          ),
                          TextButton(
                            onPressed: () => setState(() => _selectedNav = 2),
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(0, 0),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text(
                              'Ver todos',
                              style: TextStyle(
                                color: Color(0xFF60A5FA),
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Expanded(child: _buildGlowBarChart(results)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                flex: 4,
                child: _bentoCard(
                  height: 208,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Estabilidade da Conexão',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.white70,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        bestServer?.qualityLabel ?? 'Estável',
                        style: const TextStyle(
                          color: Color(0xFF60A5FA),
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(),
                      SizedBox(
                        height: 74,
                        width: double.infinity,
                        child: CustomPaint(
                          painter: _NeonSparklinePainter(
                            bestServer != null &&
                                    bestServer.samplesMs.length >= 2
                                ? bestServer.samplesMs
                                    .map((e) => e.toDouble())
                                    .toList()
                                : [22.0, 26.0, 20.0, 24.0, 19.0, 23.0],
                          ),
                        ),
                      ),
                      const Spacer(),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Jitter (Oscilação)',
                            style: TextStyle(
                              color: Colors.white54,
                              fontSize: 11,
                            ),
                          ),
                          Text(
                            bestServer?.jitterMs != null
                                ? '${bestServer!.jitterMs!.toStringAsFixed(1)} ms'
                                : 'Baixo',
                            style: const TextStyle(
                              color: Color(0xFF4ADE80),
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Linha 4: Melhores DNS (com botão Aplicar) | Status da Rede (Anel + Barras)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 6,
                child: _bentoCard(
                  height: 244,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'Melhor DNS (1 Clique)',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.white70,
                            ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: _isApplyingDns ? null : _resetDns,
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(0, 0),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text(
                              'Restaurar Padrão',
                              style: TextStyle(
                                color: Colors.white54,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: _dnsResults.isEmpty
                            ? const Center(
                                child: Text(
                                  'Clique em Analisar para testar Cloudflare, Google, Quad9, OpenDNS e AdGuard.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      color: Colors.white54, fontSize: 12),
                                ),
                              )
                            : ListView.separated(
                                itemCount: math.min(4, _dnsResults.length),
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 6),
                                itemBuilder: (context, index) {
                                  final dns = _dnsResults[index];
                                  final isBest = index == 0;
                                  final isApplied =
                                      _appliedDnsIp == dns.provider.primaryIp;
                                  return Row(
                                    children: [
                                      Icon(
                                        isApplied
                                            ? Icons.check_circle_rounded
                                            : Icons.circle,
                                        size: isApplied ? 16 : 9,
                                        color: isApplied
                                            ? const Color(0xFF00E5C3)
                                            : (isBest
                                                ? const Color(0xFF3B82F6)
                                                : Colors.white38),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          '${dns.provider.name} (${dns.provider.primaryIp})',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        dns.avgMs != null
                                            ? '${dns.avgMs!.toStringAsFixed(0)} ms'
                                            : 'Erro',
                                        style: TextStyle(
                                          color: isBest
                                              ? const Color(0xFF60A5FA)
                                              : Colors.white60,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      SizedBox(
                                        height: 26,
                                        child: ElevatedButton(
                                          onPressed: _isApplyingDns
                                              ? null
                                              : () => _applyDns(dns.provider),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: isApplied
                                                ? const Color(0xFF00E5C3)
                                                : (isBest
                                                    ? const Color(0xFF3B82F6)
                                                    : Colors.white
                                                        .withValues(alpha: 0.08)),
                                            foregroundColor: isApplied
                                                ? const Color(0xFF050811)
                                                : Colors.white,
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 10),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                          ),
                                          child: Text(
                                            isApplied ? 'Aplicado' : 'Aplicar',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                flex: 4,
                child: _bentoCard(
                  height: 244,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Status da Rede',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.white70,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: SizedBox(
                          width: 82,
                          height: 82,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              CustomPaint(
                                size: const Size(82, 82),
                                painter: _GlowRingPainter(
                                  progress: bestServer != null
                                      ? score / 100.0
                                      : 0.92,
                                  colors: const [
                                    Color(0xFF38BDF8),
                                    Color(0xFF3B82F6),
                                  ],
                                  strokeWidth: 6,
                                ),
                              ),
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    bestServer != null ? '$score%' : 'OK',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 16,
                                    ),
                                  ),
                                  Text(
                                    bestServer?.qualityLabel ?? 'Pronto',
                                    style: const TextStyle(
                                      color: Colors.white54,
                                      fontSize: 10,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Spacer(),
                      _statusBarRow(
                        'Estabilidade',
                        bestServer != null ? score / 100.0 : 0.9,
                        bestServer != null ? '$score%' : '--',
                      ),
                      const SizedBox(height: 6),
                      _statusBarRow(
                        'DNS #1',
                        bestDns?.avgMs != null
                            ? (1.0 - (bestDns!.avgMs! / 150.0)).clamp(0.15, 1.0)
                            : 0.82,
                        bestDns?.avgMs != null
                            ? '${bestDns!.avgMs!.toStringAsFixed(0)}ms'
                            : '--',
                      ),
                      const SizedBox(height: 6),
                      _statusBarRow(
                        'Pacotes OK',
                        bestServer != null
                            ? (100 - bestServer.packetLossPercent) / 100.0
                            : 1.0,
                        bestServer != null
                            ? '${(100 - bestServer.packetLossPercent).toStringAsFixed(0)}%'
                            : '100%',
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGlowBarChart(List<PingResult> results) {
    final displayServers = results.isNotEmpty
        ? results.take(6).toList()
        : _selectedGame.servers
            .take(6)
            .map(
              (s) => PingResult(
                server: s,
                samplesMs: const [],
                sent: 0,
                received: 0,
                testedAt: DateTime.now(),
              ),
            )
            .toList();

    final maxMs = displayServers
        .map((e) => e.avgMs ?? 0)
        .fold<double>(100, (prev, v) => v > prev ? v : prev);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: List.generate(displayServers.length, (index) {
        final item = displayServers[index];
        final avg = item.avgMs;
        final isBest = index == 0 && avg != null;
        final ratio = avg == null
            ? 0.25
            : (1.0 - (avg / (maxMs + 40))).clamp(0.22, 0.95);

        return Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            if (avg != null)
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: isBest
                      ? const Color(0xFF1E293B)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${avg.toStringAsFixed(0)}ms',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: isBest ? FontWeight.w800 : FontWeight.w500,
                    color: isBest ? Colors.white : Colors.white54,
                  ),
                ),
              ),
            Container(
              width: 12,
              height: 92 * ratio,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                gradient: LinearGradient(
                  colors: isBest
                      ? const [Color(0xFF38BDF8), Color(0xFF2563EB)]
                      : [
                          const Color(0xFF3B82F6).withValues(alpha: 0.7),
                          const Color(0xFF1D4ED8).withValues(alpha: 0.35),
                        ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                boxShadow: isBest
                    ? [
                        BoxShadow(
                          color: const Color(0xFF38BDF8).withValues(alpha: 0.5),
                          blurRadius: 12,
                        ),
                      ]
                    : null,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              item.server.regionCode,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isBest ? FontWeight.w700 : FontWeight.w500,
                color: isBest ? Colors.white : Colors.white54,
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildFullGamesPage() {
    return _bentoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.sports_esports_rounded,
                  color: Color(0xFF60A5FA), size: 22),
              const SizedBox(width: 10),
              Text(
                'Biblioteca de Jogos (${PingService.games.length})',
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const Spacer(),
              const Text(
                'Selecione um jogo para analisar ping e DNS',
                style: TextStyle(color: Colors.white54, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 260,
                mainAxisExtent: 195,
                crossAxisSpacing: 14,
                mainAxisSpacing: 14,
              ),
              itemCount: PingService.games.length,
              itemBuilder: (context, index) {
                final game = PingService.games[index];
                final selected = game.id == _selectedGame.id;
                final accent = Color(game.accentColorHex);
                final cached = _resultsByGame[game.id];
                final bestPing = (cached != null && cached.isNotEmpty)
                    ? cached.first.avgMs
                    : null;

                return InkWell(
                  onTap: () {
                    _selectGame(game);
                    setState(() => _selectedNav = 0);
                  },
                  borderRadius: BorderRadius.circular(18),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          accent.withValues(alpha: selected ? 0.28 : 0.12),
                          const Color(0xFF0A101E),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: selected
                            ? accent
                            : Colors.white.withValues(alpha: 0.08),
                        width: selected ? 1.8 : 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.asset(
                                game.iconAsset,
                                width: 54,
                                height: 54,
                                fit: BoxFit.cover,
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: bestPing != null
                                    ? const Color(0xFF00E5C3)
                                        .withValues(alpha: 0.16)
                                    : Colors.white.withValues(alpha: 0.06),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                bestPing != null
                                    ? '${bestPing.toStringAsFixed(0)} ms'
                                    : '${game.servers.length} regiões',
                                style: TextStyle(
                                  color: bestPing != null
                                      ? const Color(0xFF00E5C3)
                                      : Colors.white70,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          game.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          game.genre,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white54,
                            fontSize: 11,
                          ),
                        ),
                        const Spacer(),
                        SizedBox(
                          width: double.infinity,
                          height: 32,
                          child: ElevatedButton(
                            onPressed: _isRunning
                                ? null
                                : () {
                                    _selectGame(game);
                                    setState(() => _selectedNav = 0);
                                    _runFullAnalysis();
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: accent,
                              foregroundColor: const Color(0xFF050811),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              padding: EdgeInsets.zero,
                            ),
                            child: Text(
                              selected ? 'Analisar Agora' : 'Abrir & Analisar',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFullServersPage(List<PingResult> results) {
    return _bentoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Servidores — ${_selectedGame.name}',
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const Spacer(),
              ElevatedButton.icon(
                onPressed: _isRunning ? null : _runFullAnalysis,
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(_isRunning ? 'Analisando...' : 'Reanalisar'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: results.isEmpty
                ? const Center(
                    child: Text(
                      'Clique em Reanalisar para medir todos os servidores.',
                      style: TextStyle(color: Colors.white60),
                    ),
                  )
                : ListView.separated(
                    itemCount: results.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, i) {
                      final r = results[i];
                      return ListTile(
                        tileColor: Colors.white.withValues(alpha: 0.04),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        title: Text(r.server.name,
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(
                          '${r.server.city} • Jitter: ${r.jitterMs?.toStringAsFixed(1) ?? '-'} ms • Perda: ${r.packetLossPercent.toStringAsFixed(0)}%',
                          style: const TextStyle(color: Colors.white60),
                        ),
                        trailing: Text(
                          r.avgMs != null
                              ? '${r.avgMs!.toStringAsFixed(0)} ms'
                              : 'Offline',
                          style: const TextStyle(
                            color: Color(0xFF38BDF8),
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddCustomDnsDialog() async {
    final nameCtrl = TextEditingController();
    final primaryCtrl = TextEditingController();
    final secondaryCtrl = TextEditingController();

    final created = await showDialog<DnsProvider>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0D1322),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFF1E2D4A)),
        ),
        title: const Text('Adicionar DNS Personalizado'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Nome (ex.: Meu DNS)',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: primaryCtrl,
              decoration: const InputDecoration(
                labelText: 'IP Primário (ex.: 1.1.1.1)',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: secondaryCtrl,
              decoration: const InputDecoration(
                labelText: 'IP Secundário (opcional)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              final p = primaryCtrl.text.trim();
              if (p.isEmpty) return;
              final s = secondaryCtrl.text.trim();
              Navigator.pop(
                ctx,
                DnsProvider(
                  name: nameCtrl.text.trim().isEmpty
                      ? 'DNS Personalizado'
                      : nameCtrl.text.trim(),
                  primaryIp: p,
                  secondaryIp: s.isEmpty ? p : s,
                  description: 'Adicionado manualmente pelo usuário',
                ),
              );
            },
            child: const Text('Adicionar & Testar'),
          ),
        ],
      ),
    );

    if (created == null || !mounted) return;
    setState(() => _customDnsProviders.add(created));
    final res = await _dnsService.benchmarkProvider(created);
    if (!mounted) return;
    setState(() {
      _dnsResults = [..._dnsResults, res]
        ..sort((a, b) => (a.avgMs ?? 99999).compareTo(b.avgMs ?? 99999));
    });
  }

  Widget _buildFullDnsPage() {
    return _bentoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Benchmark de DNS (${_allDnsProviders.length} servidores)',
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const Spacer(),
              ElevatedButton.icon(
                onPressed: _showAddCustomDnsDialog,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF3B82F6),
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Adicionar DNS'),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: _isApplyingDns ? null : _resetDns,
                icon: const Icon(Icons.restore, size: 16),
                label: const Text('Restaurar Padrão'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: _dnsResults.isEmpty
                ? const Center(
                    child: Text(
                      'Execute uma análise no Painel para comparar os DNS.',
                      style: TextStyle(color: Colors.white60),
                    ),
                  )
                : ListView.separated(
                    itemCount: _dnsResults.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, i) {
                      final dns = _dnsResults[i];
                      final isApplied = _appliedDnsIp == dns.provider.primaryIp;
                      return ListTile(
                        tileColor: Colors.white.withValues(alpha: 0.04),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        title: Text(
                          '${dns.provider.name} (${dns.provider.primaryIp})',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          'Secundário: ${dns.provider.secondaryIp} • ${dns.provider.description}',
                          style: const TextStyle(
                              color: Colors.white60, fontSize: 12),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              dns.avgMs != null
                                  ? '${dns.avgMs!.toStringAsFixed(0)} ms'
                                  : 'Erro',
                              style: const TextStyle(
                                color: Color(0xFF38BDF8),
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(width: 12),
                            ElevatedButton(
                              onPressed: _isApplyingDns
                                  ? null
                                  : () => _applyDns(dns.provider),
                              child: Text(isApplied ? 'Aplicado' : 'Aplicar'),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _enableGameMode() async {
    if (_isOptimizing) return;
    setState(() => _isOptimizing = true);
    final res = await _optimizerService.enableGameModeWindows();
    if (!mounted) return;
    setState(() {
      _isOptimizing = false;
      if (res.success) _gameModeActive = true;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(res.message),
        backgroundColor:
            res.success ? const Color(0xFF0A8F84) : const Color(0xFFB71C1C),
      ),
    );
  }

  Future<void> _clearMemoryCache() async {
    if (_isCleaningRam) return;
    setState(() => _isCleaningRam = true);
    final res = await _optimizerService.clearMemoryCacheWindows();
    if (!mounted) return;
    setState(() => _isCleaningRam = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(res.message),
        backgroundColor:
            res.success ? const Color(0xFF0A8F84) : const Color(0xFFB71C1C),
      ),
    );
  }

  Future<void> _restoreBalancedMode() async {
    if (_isOptimizing) return;
    setState(() => _isOptimizing = true);
    final res = await _optimizerService.restoreBalancedWindows();
    if (!mounted) return;
    setState(() {
      _isOptimizing = false;
      if (res.success) _gameModeActive = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(res.message),
        backgroundColor:
            res.success ? const Color(0xFF0A8F84) : const Color(0xFFB71C1C),
      ),
    );
  }

  Future<void> _runTraceroute() async {
    if (_isTracing) return;
    final results = _currentServerResults;
    final targetHost = results.isNotEmpty
        ? results.first.server.host
        : _selectedGame.servers.first.host;

    setState(() {
      _isTracing = true;
      _traceHops = [];
    });

    final hops = await _optimizerService.runTraceroute(targetHost);
    if (!mounted) return;
    setState(() {
      _traceHops = hops;
      _isTracing = false;
    });
  }

  Widget _buildFullTipsPage() {
    final targetServer = _currentServerResults.isNotEmpty
        ? _currentServerResults.first.server
        : _selectedGame.servers.first;

    return SingleChildScrollView(
      child: Column(
        children: [
          // Card 1: Modo Jogo 1-Clique (Windows)
          _bentoCard(
            tint: _gameModeActive
                ? const Color(0xFF0A8F84).withValues(alpha: 0.16)
                : const Color(0xFF1D4ED8).withValues(alpha: 0.14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: (_gameModeActive
                                ? const Color(0xFF00E5C3)
                                : const Color(0xFF3B82F6))
                            .withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.rocket_launch_rounded,
                        color: _gameModeActive
                            ? const Color(0xFF00E5C3)
                            : const Color(0xFF60A5FA),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Modo Jogo 1-Clique (Windows)',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            _gameModeActive
                                ? 'Ativo: Alto Desempenho + Game Mode + TCP otimizado + DNS limpo'
                                : 'Ativa Alto Desempenho, Game Mode do Windows, otimiza TCP e limpa o cache DNS.',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      onPressed: _isOptimizing ? null : _enableGameMode,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _gameModeActive
                            ? const Color(0xFF00E5C3)
                            : const Color(0xFF3B82F6),
                        foregroundColor: _gameModeActive
                            ? const Color(0xFF050811)
                            : Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: _isOptimizing
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Icon(_gameModeActive
                              ? Icons.check_circle_rounded
                              : Icons.bolt_rounded),
                      label: Text(
                        _gameModeActive ? 'Modo Jogo Ativo' : 'Ativar Modo Jogo',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: _isCleaningRam ? null : _clearMemoryCache,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF7C3AED),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: _isCleaningRam
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.memory_rounded, size: 18),
                      label: Text(
                        _isCleaningRam ? 'Limpando...' : 'Limpar RAM',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: _isOptimizing ? null : _restoreBalancedMode,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white70,
                        side: const BorderSide(color: Colors.white24),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('Restaurar'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'O que o Modo Jogo aplica no seu Windows (características):',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _featureChip(
                      Icons.battery_charging_full_rounded,
                      'Energia em Alto Desempenho',
                      'Impede redução de clock da CPU e economia na placa de rede.',
                    ),
                    _featureChip(
                      Icons.sports_esports_rounded,
                      'Windows Game Mode',
                      'Prioriza o jogo e reduz atividades em segundo plano.',
                    ),
                    _featureChip(
                      Icons.speed_rounded,
                      'Otimização TCP (RSS & Auto-Tuning)',
                      'Distribui pacotes de rede nos núcleos da CPU com menor atraso.',
                    ),
                    _featureChip(
                      Icons.cleaning_services_rounded,
                      'Limpeza de Cache DNS',
                      'Remove rotas antigas para usar o DNS mais rápido imediatamente.',
                    ),
                    _featureChip(
                      Icons.memory_rounded,
                      'Limpeza de Cache de Memória (RAM)',
                      'Libera memória RAM presa em processos ociosos para evitar travamentos.',
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Row(
                  children: [
                    Icon(Icons.verified_user_rounded,
                        color: Color(0xFF00E5C3), size: 15),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '100% seguro e reversível: usa comandos nativos do Windows e você pode clicar em "Restaurar" quando quiser.',
                        style: TextStyle(color: Colors.white54, fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Card 2: Traceroute Visual (Diagnóstico de Rota)
          _bentoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.alt_route_rounded,
                        color: Color(0xFFFB923C), size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Traceroute Visual — ${_selectedGame.name}',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'Destino: ${targetServer.name} (${targetServer.host}) • Localiza gargalos entre seu roteador e o servidor',
                            style: const TextStyle(
                                color: Colors.white54, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: _isTracing ? null : _runTraceroute,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFEA580C),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: _isTracing
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.radar_rounded, size: 18),
                      label: Text(
                        _isTracing ? 'Rastreando...' : 'Rastrear Rota',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (_isTracing)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 18),
                    child: Center(
                      child: Text(
                        'Mapeando saltos da rota (pode levar ~10 segundos)...',
                        style: TextStyle(color: Colors.white60, fontSize: 13),
                      ),
                    ),
                  )
                else if (_traceHops.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'Clique em "Rastrear Rota" para ver cada salto até o servidor e identificar onde o ping sobe.',
                      style: TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                  )
                else
                  Column(
                    children: _traceHops.map((hop) {
                      final color = hop.timedOut
                          ? Colors.white38
                          : (hop.avgMs != null && hop.avgMs! > 80
                              ? const Color(0xFFFB923C)
                              : const Color(0xFF00E5C3));
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.04),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${hop.hopNumber}',
                                style: TextStyle(
                                  color: color,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                hop.host,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Text(
                              hop.avgMs != null ? '${hop.avgMs} ms' : '*',
                              style: TextStyle(
                                color: color,
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Card 3: Recomendações Personalizadas
          _bentoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Recomendações — ${_selectedGame.name}',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                if (_recommendations.isEmpty)
                  const Text(
                    'Execute uma análise no Painel para ver recomendações personalizadas para sua conexão.',
                    style: TextStyle(color: Colors.white54, fontSize: 12),
                  )
                else
                  Column(
                    children: _recommendations
                        .map(
                          (tip) => Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.04),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.check_circle_rounded,
                                    color: Color(0xFF00E5C3), size: 18),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(tip,
                                      style: const TextStyle(fontSize: 13)),
                                ),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static const String _pixKey = 'f39d8a4a-5bc6-401a-90d7-753fb3c993ef';

  Future<void> _copyPixKey() async {
    await Clipboard.setData(const ClipboardData(text: _pixKey));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text('Chave Pix copiada! Obrigado por apoiar o projeto!'),
        backgroundColor: Color(0xFF0A8F84),
      ),
    );
  }

  Widget _buildDonationFooter() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF0D1322).withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF19243D)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: const Color(0xFF00E5C3).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.favorite_rounded,
              color: Color(0xFF00E5C3),
              size: 16,
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Apoie o desenvolvimento • Doação via Pix: $_pixKey',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white70,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            height: 30,
            child: ElevatedButton.icon(
              onPressed: _copyPixKey,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00E5C3),
                foregroundColor: const Color(0xFF050811),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              icon: const Icon(Icons.copy_rounded, size: 14),
              label: const Text(
                'Copiar Pix',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _featureChip(IconData icon, String title, String subtitle) {
    return Container(
      width: 280,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF1E2D4A)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const Color(0xFF60A5FA), size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Colors.white60,
                    fontSize: 11,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bentoCard({
    required Widget child,
    double? height,
    Color? tint,
  }) {
    return Container(
      height: height,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tint ?? const Color(0xFF0D1322).withValues(alpha: 0.86),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF19243D)),
      ),
      child: child,
    );
  }

  Widget _miniMetric(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(color: Colors.white54, fontSize: 11)),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
      ],
    );
  }

  Widget _statusBarRow(String label, double value, String trailing) {
    return Row(
      children: [
        SizedBox(
          width: 72,
          child: Text(
            label,
            style: const TextStyle(color: Colors.white60, fontSize: 11),
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: value.clamp(0.05, 1.0),
              minHeight: 5,
              backgroundColor: Colors.white10,
              valueColor:
                  const AlwaysStoppedAnimation<Color>(Color(0xFF3B82F6)),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 34,
          child: Text(
            trailing,
            textAlign: TextAlign.right,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _GlowRingPainter extends CustomPainter {
  final double progress;
  final List<Color> colors;
  final double strokeWidth;

  _GlowRingPainter({
    required this.progress,
    required this.colors,
    this.strokeWidth = 9,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final bgPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, bgPaint);

    final sweep = 2 * math.pi * progress.clamp(0.05, 1.0);
    final glowPaint = Paint()
      ..shader = SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: 1.5 * math.pi,
        colors: colors,
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = strokeWidth + 4
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);

    final fgPaint = Paint()
      ..shader = SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: 1.5 * math.pi,
        colors: colors,
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = strokeWidth;

    canvas.drawArc(rect, -math.pi / 2, sweep, false, glowPaint);
    canvas.drawArc(rect, -math.pi / 2, sweep, false, fgPaint);
  }

  @override
  bool shouldRepaint(covariant _GlowRingPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _NeonSparklinePainter extends CustomPainter {
  final List<double> values;

  _NeonSparklinePainter(this.values);

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final minV = values.reduce(math.min);
    final maxV = values.reduce(math.max);
    final range = (maxV - minV).abs() < 1 ? 10.0 : (maxV - minV);

    final points = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final x = (i / (values.length - 1)) * size.width;
      final normalized = (values[i] - minV) / range;
      final y = size.height - (normalized * (size.height - 16) + 8);
      points.add(Offset(x, y));
    }

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 0; i < points.length - 1; i++) {
      final midX = (points[i].dx + points[i + 1].dx) / 2;
      path.cubicTo(
        midX,
        points[i].dy,
        midX,
        points[i + 1].dy,
        points[i + 1].dx,
        points[i + 1].dy,
      );
    }

    final glowPaint = Paint()
      ..color = const Color(0xFF38BDF8).withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);

    final linePaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF1D4ED8), Color(0xFF38BDF8), Color(0xFF60A5FA)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;

    canvas.drawPath(path, glowPaint);
    canvas.drawPath(path, linePaint);

    final dotGlow = Paint()
      ..color = const Color(0xFF60A5FA).withValues(alpha: 0.6)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    final dotCore = Paint()..color = Colors.white;

    for (final p in points) {
      canvas.drawCircle(p, 4.5, dotGlow);
      canvas.drawCircle(p, 2.2, dotCore);
    }
  }

  @override
  bool shouldRepaint(covariant _NeonSparklinePainter oldDelegate) =>
      oldDelegate.values != values;
}
