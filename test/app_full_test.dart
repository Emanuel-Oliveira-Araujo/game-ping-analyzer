import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lol_ping_analyzer/main.dart';
import 'package:lol_ping_analyzer/services/dns_service.dart';
import 'package:lol_ping_analyzer/services/optimizer_service.dart';
import 'package:lol_ping_analyzer/services/ping_service.dart';

void main() {
  testWidgets('Navega por todas as 5 abas sem overflow e valida rodape Pix e marca dagua', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const LolPingAnalyzerApp());

    // 1. Painel
    expect(find.text('Game Ping Analyzer'), findsOneWidget);
    expect(find.text('Emanuel - Troll ²'), findsOneWidget);
    expect(find.text('Copiar Pix'), findsOneWidget);

    // 2. Jogos
    await tester.tap(find.byIcon(Icons.sports_esports_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Biblioteca de Jogos (5)'), findsOneWidget);
    expect(find.text('League of Legends'), findsOneWidget);
    expect(find.text('Dota 2'), findsOneWidget);
    expect(find.text('Valorant'), findsOneWidget);
    expect(find.text('Counter-Strike 2'), findsOneWidget);
    expect(find.text('Fortnite'), findsOneWidget);

    // 3. Servidores
    await tester.tap(find.byIcon(Icons.dns_rounded));
    await tester.pumpAndSettle();
    expect(find.textContaining('Servidores —'), findsOneWidget);

    // 4. DNS
    await tester.tap(find.byIcon(Icons.router_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Benchmark de DNS (25 servidores)'), findsOneWidget);
    expect(find.text('Adicionar DNS'), findsOneWidget);

    // 5. Otimizar
    await tester.tap(find.byIcon(Icons.auto_fix_high_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Modo Jogo 1-Clique (Windows)'), findsOneWidget);
    expect(find.text('Ativar Modo Jogo'), findsOneWidget);
    expect(find.text('Limpar RAM'), findsOneWidget);
    expect(find.text('Rastrear Rota'), findsOneWidget);
    expect(find.text('Energia em Alto Desempenho'), findsOneWidget);
    expect(find.text('Limpeza de Cache de Memória (RAM)'), findsOneWidget);
  });

  test('Teste real de rede: PingService mede servidor BR do LoL com RTT e jitter', () async {
    final pingService = PingService();
    final brServer = PingService.games.first.servers.first;
    final res = await pingService.measureServer(brServer, attempts: 3);

    expect(res.sent, 3);
    expect(res.received, greaterThan(0), reason: 'Servidor BR deve responder ao TCP 443');
    expect(res.avgMs, isNotNull);
    expect(res.jitterMs, isNotNull);
  });

  test('Teste real de rede: DnsService testa 25 servidores DNS em paralelo', () async {
    final dnsService = DnsService();
    expect(DnsService.providers.length, 25);

    final results = await Future.wait(
      DnsService.providers.map((p) => dnsService.benchmarkProvider(p, attempts: 2)),
    );
    final responding = results.where((r) => r.avgMs != null).toList();
    expect(responding.length, greaterThanOrEqualTo(15),
        reason: 'A maioria dos 25 DNS deve responder normalmente');
  });

  test('Teste real de rede: OptimizerService executa Traceroute no Windows', () async {
    final optimizer = OptimizerService();
    final hops = await optimizer.runTraceroute('dynamodb.sa-east-1.amazonaws.com', maxHops: 4);
    expect(hops, isNotEmpty, reason: 'Traceroute deve retornar saltos de rede');
  });
}
