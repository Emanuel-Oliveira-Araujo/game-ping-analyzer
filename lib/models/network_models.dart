class GameServer {
  final String id;
  final String name;
  final String regionCode;
  final String city;
  final String host;
  final int port;

  const GameServer({
    required this.id,
    required this.name,
    required this.regionCode,
    required this.city,
    required this.host,
    this.port = 443,
  });
}

class GameProfile {
  final String id;
  final String name;
  final String shortName;
  final String genre;
  final String iconAsset;
  final int accentColorHex;
  final List<GameServer> servers;

  const GameProfile({
    required this.id,
    required this.name,
    required this.shortName,
    required this.genre,
    required this.iconAsset,
    required this.accentColorHex,
    required this.servers,
  });
}

enum PingQuality {
  excelente,
  bom,
  aceitavel,
  instavel,
  critico,
  offline,
}

class PingResult {
  final GameServer server;
  final List<int> samplesMs;
  final int sent;
  final int received;
  final DateTime testedAt;

  const PingResult({
    required this.server,
    required this.samplesMs,
    required this.sent,
    required this.received,
    required this.testedAt,
  });

  double get packetLossPercent =>
      sent == 0 ? 100.0 : ((sent - received) / sent) * 100.0;

  int? get minMs =>
      samplesMs.isEmpty ? null : samplesMs.reduce((a, b) => a < b ? a : b);

  int? get maxMs =>
      samplesMs.isEmpty ? null : samplesMs.reduce((a, b) => a > b ? a : b);

  double? get avgMs => samplesMs.isEmpty
      ? null
      : samplesMs.reduce((a, b) => a + b) / samplesMs.length;

  /// Jitter calculado como a média das diferenças absolutas entre amostras consecutivas.
  double? get jitterMs {
    if (samplesMs.length < 2) return samplesMs.isEmpty ? null : 0.0;
    double totalDiff = 0;
    for (var i = 1; i < samplesMs.length; i++) {
      totalDiff += (samplesMs[i] - samplesMs[i - 1]).abs();
    }
    return totalDiff / (samplesMs.length - 1);
  }

  PingQuality get quality {
    final avg = avgMs;
    final jitter = jitterMs ?? 0;
    if (avg == null || received == 0) return PingQuality.offline;
    if (packetLossPercent >= 20 || avg >= 150) return PingQuality.critico;
    if (packetLossPercent > 0 || jitter > 25 || avg >= 95) {
      return PingQuality.instavel;
    }
    if (avg <= 35 && jitter <= 8) return PingQuality.excelente;
    if (avg <= 65 && jitter <= 15) return PingQuality.bom;
    return PingQuality.aceitavel;
  }

  String get qualityLabel {
    switch (quality) {
      case PingQuality.excelente:
        return 'Excelente';
      case PingQuality.bom:
        return 'Bom';
      case PingQuality.aceitavel:
        return 'Aceitável';
      case PingQuality.instavel:
        return 'Instável';
      case PingQuality.critico:
        return 'Crítico';
      case PingQuality.offline:
        return 'Sem resposta';
    }
  }
}

class DnsProvider {
  final String name;
  final String primaryIp;
  final String secondaryIp;
  final String description;

  const DnsProvider({
    required this.name,
    required this.primaryIp,
    required this.secondaryIp,
    required this.description,
  });
}

class DnsResult {
  final DnsProvider provider;
  final double? avgMs;
  final int? minMs;
  final int? maxMs;
  final double packetLossPercent;

  const DnsResult({
    required this.provider,
    required this.avgMs,
    required this.minMs,
    required this.maxMs,
    required this.packetLossPercent,
  });
}
