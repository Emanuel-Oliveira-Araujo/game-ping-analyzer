import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lol_ping_analyzer/main.dart';

void main() {
  testWidgets('Renderiza painel Bento Neon do Game Ping Analyzer', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const LolPingAnalyzerApp());
    expect(find.text('Game Ping Analyzer'), findsOneWidget);
    expect(find.text('League of Legends'), findsWidgets);
    expect(find.text('Analisar'), findsOneWidget);
    expect(find.text('Qualidade da Rota'), findsOneWidget);
    expect(find.text('Melhor DNS (1 Clique)'), findsOneWidget);
  });
}
