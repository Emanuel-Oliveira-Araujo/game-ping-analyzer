import 'dart:async';
import 'dart:io';

import '../models/network_models.dart';

class PingService {
  static const List<GameProfile> games = [
    GameProfile(
      id: 'lol',
      name: 'League of Legends',
      shortName: 'LoL',
      genre: 'MOBA • Riot Games',
      iconAsset: 'assets/icons/lol.jpg',
      accentColorHex: 0xFFC89B3C,
      servers: [
        GameServer(
          id: 'lol-br',
          name: 'Brasil (BR1)',
          regionCode: 'BR',
          city: 'São Paulo',
          host: 'dynamodb.sa-east-1.amazonaws.com',
        ),
        GameServer(
          id: 'lol-las',
          name: 'América Latina Sul (LAS)',
          regionCode: 'LAS',
          city: 'Santiago',
          host: 'la2.api.riotgames.com',
        ),
        GameServer(
          id: 'lol-lan',
          name: 'América Latina Norte (LAN)',
          regionCode: 'LAN',
          city: 'Miami (Costa Leste EUA)',
          host: 'dynamodb.us-east-1.amazonaws.com',
        ),
        GameServer(
          id: 'lol-na',
          name: 'América do Norte (NA1)',
          regionCode: 'NA',
          city: 'Chicago / Centro-Oeste EUA',
          host: 'dynamodb.us-east-2.amazonaws.com',
        ),
        GameServer(
          id: 'lol-euw',
          name: 'Europa Oeste (EUW1)',
          regionCode: 'EUW',
          city: 'Amsterdã / Frankfurt',
          host: 'dynamodb.eu-central-1.amazonaws.com',
        ),
        GameServer(
          id: 'lol-kr',
          name: 'Coreia (KR)',
          regionCode: 'KR',
          city: 'Seul',
          host: 'dynamodb.ap-northeast-2.amazonaws.com',
        ),
      ],
    ),
    GameProfile(
      id: 'dota2',
      name: 'Dota 2',
      shortName: 'Dota 2',
      genre: 'MOBA • Valve',
      iconAsset: 'assets/icons/dota2.jpg',
      accentColorHex: 0xFFE53935,
      servers: [
        GameServer(
          id: 'dota-br',
          name: 'Brasil (GRU)',
          regionCode: 'BR',
          city: 'São Paulo',
          host: 'dynamodb.sa-east-1.amazonaws.com',
        ),
        GameServer(
          id: 'dota-use',
          name: 'US East',
          regionCode: 'USE',
          city: 'Virgínia (EUA)',
          host: 'dynamodb.us-east-1.amazonaws.com',
        ),
        GameServer(
          id: 'dota-usw',
          name: 'US West',
          regionCode: 'USW',
          city: 'Oregon (EUA)',
          host: 'dynamodb.us-west-2.amazonaws.com',
        ),
        GameServer(
          id: 'dota-euw',
          name: 'Europa Oeste',
          regionCode: 'EUW',
          city: 'Luxemburgo / Frankfurt',
          host: 'dynamodb.eu-central-1.amazonaws.com',
        ),
        GameServer(
          id: 'dota-sea',
          name: 'Sudeste Asiático (SEA)',
          regionCode: 'SEA',
          city: 'Singapura',
          host: 'dynamodb.ap-southeast-1.amazonaws.com',
        ),
      ],
    ),
    GameProfile(
      id: 'valorant',
      name: 'Valorant',
      shortName: 'Valorant',
      genre: 'FPS Tático • Riot Games',
      iconAsset: 'assets/icons/valorant.jpg',
      accentColorHex: 0xFFFF4655,
      servers: [
        GameServer(
          id: 'val-br',
          name: 'São Paulo (BR)',
          regionCode: 'BR',
          city: 'São Paulo',
          host: 'dynamodb.sa-east-1.amazonaws.com',
        ),
        GameServer(
          id: 'val-miami',
          name: 'Miami (LATAM)',
          regionCode: 'MIA',
          city: 'Miami / Costa Leste',
          host: 'dynamodb.us-east-1.amazonaws.com',
        ),
        GameServer(
          id: 'val-na',
          name: 'Illinois / Virgínia (NA)',
          regionCode: 'NA',
          city: 'Centro-Oeste EUA',
          host: 'dynamodb.us-east-2.amazonaws.com',
        ),
        GameServer(
          id: 'val-eu',
          name: 'Frankfurt (EU)',
          regionCode: 'EU',
          city: 'Frankfurt',
          host: 'dynamodb.eu-central-1.amazonaws.com',
        ),
        GameServer(
          id: 'val-tokyo',
          name: 'Tóquio (AP)',
          regionCode: 'JP',
          city: 'Tóquio',
          host: 'dynamodb.ap-northeast-1.amazonaws.com',
        ),
      ],
    ),
    GameProfile(
      id: 'cs2',
      name: 'Counter-Strike 2',
      shortName: 'CS2',
      genre: 'FPS Competitivo • Valve',
      iconAsset: 'assets/icons/cs2.jpg',
      accentColorHex: 0xFFDE9B35,
      servers: [
        GameServer(
          id: 'cs2-gru',
          name: 'Brasil (GRU)',
          regionCode: 'BR',
          city: 'São Paulo',
          host: 'dynamodb.sa-east-1.amazonaws.com',
        ),
        GameServer(
          id: 'cs2-us-east',
          name: 'EUA Leste (IAD)',
          regionCode: 'USE',
          city: 'Virgínia',
          host: 'dynamodb.us-east-1.amazonaws.com',
        ),
        GameServer(
          id: 'cs2-us-mid',
          name: 'EUA Centro (ORD)',
          regionCode: 'USC',
          city: 'Ohio / Chicago',
          host: 'dynamodb.us-east-2.amazonaws.com',
        ),
        GameServer(
          id: 'cs2-eu',
          name: 'Europa Central (FRA)',
          regionCode: 'EU',
          city: 'Frankfurt',
          host: 'dynamodb.eu-central-1.amazonaws.com',
        ),
      ],
    ),
    GameProfile(
      id: 'fortnite',
      name: 'Fortnite',
      shortName: 'Fortnite',
      genre: 'Battle Royale • Epic Games',
      iconAsset: 'assets/icons/fortnite.jpg',
      accentColorHex: 0xFF38BDF8,
      servers: [
        GameServer(
          id: 'fn-br',
          name: 'Brasil (BR)',
          regionCode: 'BR',
          city: 'São Paulo',
          host: 'dynamodb.sa-east-1.amazonaws.com',
        ),
        GameServer(
          id: 'fn-nae',
          name: 'NA-East',
          regionCode: 'NAE',
          city: 'Virgínia (EUA)',
          host: 'dynamodb.us-east-1.amazonaws.com',
        ),
        GameServer(
          id: 'fn-nac',
          name: 'NA-Central',
          regionCode: 'NAC',
          city: 'Centro EUA',
          host: 'dynamodb.us-east-2.amazonaws.com',
        ),
        GameServer(
          id: 'fn-eu',
          name: 'Europa (EU)',
          regionCode: 'EU',
          city: 'Frankfurt',
          host: 'dynamodb.eu-central-1.amazonaws.com',
        ),
        GameServer(
          id: 'fn-asia',
          name: 'Ásia',
          regionCode: 'AS',
          city: 'Tóquio',
          host: 'dynamodb.ap-northeast-1.amazonaws.com',
        ),
      ],
    ),
  ];

  /// Mede a latência TCP real (funciona igualmente no Windows, Android e iOS sem root/admin).
  Future<PingResult> measureServer(
    GameServer server, {
    int attempts = 5,
    Duration timeout = const Duration(seconds: 2),
  }) async {
    final samples = <int>[];

    InternetAddress? targetAddress;
    try {
      final addresses = await InternetAddress.lookup(server.host)
          .timeout(timeout);
      if (addresses.isNotEmpty) {
        targetAddress = addresses.first;
      }
    } catch (_) {
      targetAddress = null;
    }

    for (var i = 0; i < attempts; i++) {
      final sw = Stopwatch()..start();
      Socket? socket;
      try {
        socket = await Socket.connect(
          targetAddress ?? server.host,
          server.port,
          timeout: timeout,
        );
        sw.stop();
        samples.add(sw.elapsedMilliseconds);
      } catch (_) {
        sw.stop();
      } finally {
        socket?.destroy();
      }

      if (i < attempts - 1) {
        await Future<void>.delayed(const Duration(milliseconds: 120));
      }
    }

    return PingResult(
      server: server,
      samplesMs: samples,
      sent: attempts,
      received: samples.length,
      testedAt: DateTime.now(),
    );
  }

  /// Gera recomendações práticas com base no melhor resultado do jogo selecionado.
  List<String> buildRecommendations(
    GameProfile game,
    PingResult? bestServerResult,
    DnsResult? bestDns,
  ) {
    final tips = <String>[];

    if (bestServerResult == null || bestServerResult.avgMs == null) {
      tips.add(
        'Não foi possível alcançar os servidores de ${game.name}. Verifique sua conexão com a internet ou firewall.',
      );
      return tips;
    }

    final avg = bestServerResult.avgMs!;
    final jitter = bestServerResult.jitterMs ?? 0;
    final loss = bestServerResult.packetLossPercent;

    tips.add(
      'Melhor servidor para ${game.name}: ${bestServerResult.server.name} (${bestServerResult.server.city}) com média de ${avg.toStringAsFixed(0)} ms.',
    );

    if (bestDns != null && bestDns.avgMs != null) {
      tips.add(
        'DNS mais rápido na sua rede: ${bestDns.provider.name} (${bestDns.provider.primaryIp} / ${bestDns.provider.secondaryIp}) — ${bestDns.avgMs!.toStringAsFixed(0)} ms.',
      );
    }

    if (loss > 0) {
      tips.add(
        'Houve ${loss.toStringAsFixed(0)}% de perda de pacotes. Evite Wi-Fi com sinal fraco; prefira cabo Ethernet (no PC) ou Wi-Fi 5 GHz perto do roteador (no celular).',
      );
    }

    if (jitter > 15) {
      tips.add(
        'Jitter elevado (${jitter.toStringAsFixed(1)} ms): feche downloads, streams ou uploads em segundo plano (bufferbloat) antes de abrir a partida.',
      );
    }

    if (Platform.isWindows) {
      tips.add(
        'No Windows: mantenha o cabo de rede conectado, desative downloads do Windows Update durante partidas e aplique o DNS recomendado nas configurações do adaptador.',
      );
    } else {
      tips.add(
        'No celular: use Wi-Fi 5 GHz ou 5G estável, ative o Modo Jogo do aparelho e configure o DNS Privado recomendado nas configurações de rede.',
      );
    }

    return tips;
  }
}
