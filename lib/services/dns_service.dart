import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models/network_models.dart';

class DnsApplyResult {
  final bool success;
  final String message;

  const DnsApplyResult({required this.success, required this.message});
}

class DnsService {
  static const List<DnsProvider> providers = [
    DnsProvider(
      name: 'Cloudflare',
      primaryIp: '1.1.1.1',
      secondaryIp: '1.0.0.1',
      description: 'Baixíssima latência e foco em velocidade para jogos',
    ),
    DnsProvider(
      name: 'Google Public DNS',
      primaryIp: '8.8.8.8',
      secondaryIp: '8.8.4.4',
      description: 'Alta estabilidade e rotas otimizadas globalmente',
    ),
    DnsProvider(
      name: 'Quad9',
      primaryIp: '9.9.9.9',
      secondaryIp: '149.112.112.112',
      description: 'Segurança contra domínios maliciosos com boa latência',
    ),
    DnsProvider(
      name: 'OpenDNS',
      primaryIp: '208.67.222.222',
      secondaryIp: '208.67.220.220',
      description: 'Tradicional e confiável para conexões residenciais',
    ),
    DnsProvider(
      name: 'AdGuard DNS',
      primaryIp: '94.140.14.14',
      secondaryIp: '94.140.15.15',
      description: 'Bloqueio de anúncios e rastreadores em nível de DNS',
    ),
    DnsProvider(
      name: 'Cloudflare Security',
      primaryIp: '1.1.1.2',
      secondaryIp: '1.0.0.2',
      description: 'Velocidade Cloudflare com proteção contra malware',
    ),
    DnsProvider(
      name: 'Level3 / Lumen',
      primaryIp: '4.2.2.1',
      secondaryIp: '4.2.2.2',
      description: 'Backbone Tier-1 clássico e muito estável',
    ),
    DnsProvider(
      name: 'NextDNS',
      primaryIp: '45.90.28.0',
      secondaryIp: '45.90.30.0',
      description: 'Rede Anycast com servidores no Brasil',
    ),
    DnsProvider(
      name: 'CleanBrowsing',
      primaryIp: '185.228.168.9',
      secondaryIp: '185.228.169.9',
      description: 'Anycast rápido com filtro de segurança',
    ),
    DnsProvider(
      name: 'Control D',
      primaryIp: '76.76.2.0',
      secondaryIp: '76.76.10.0',
      description: 'DNS moderno focado em baixa latência',
    ),
    DnsProvider(
      name: 'Gcore Gaming DNS',
      primaryIp: '95.85.95.85',
      secondaryIp: '2.56.220.2',
      description: 'Rede global voltada para jogos com PoP em São Paulo',
    ),
    DnsProvider(
      name: 'DNS.SB',
      primaryIp: '185.222.222.222',
      secondaryIp: '45.11.45.11',
      description: 'Anycast global sem registros e alta velocidade',
    ),
    DnsProvider(
      name: 'Verisign Public DNS',
      primaryIp: '64.6.64.6',
      secondaryIp: '64.6.65.6',
      description: 'Alta disponibilidade e rotas estáveis',
    ),
    DnsProvider(
      name: 'Comodo Secure DNS',
      primaryIp: '8.26.56.26',
      secondaryIp: '8.20.247.20',
      description: 'Foco em segurança e estabilidade',
    ),
    DnsProvider(
      name: 'Mullvad DNS',
      primaryIp: '194.242.2.2',
      secondaryIp: '194.242.2.3',
      description: 'Foco em privacidade e resposta rápida',
    ),
    DnsProvider(
      name: 'Quad9 ECS (Rotas Próximas)',
      primaryIp: '9.9.9.11',
      secondaryIp: '149.112.112.11',
      description: 'Suporte a EDNS Client Subnet para rotas mais curtas em CDNs/jogos',
    ),
    DnsProvider(
      name: 'Quad9 Unsecured',
      primaryIp: '9.9.9.10',
      secondaryIp: '149.112.112.10',
      description: 'Quad9 sem filtragem, focado em velocidade pura',
    ),
    DnsProvider(
      name: 'Cloudflare Family',
      primaryIp: '1.1.1.3',
      secondaryIp: '1.0.0.3',
      description: 'Cloudflare com proteção contra malware e conteúdo adulto',
    ),
    DnsProvider(
      name: 'AdGuard Unfiltered',
      primaryIp: '94.140.14.140',
      secondaryIp: '94.140.14.141',
      description: 'Rede AdGuard sem bloqueios, foco em baixa latência',
    ),
    DnsProvider(
      name: 'OpenDNS FamilyShield',
      primaryIp: '208.67.222.123',
      secondaryIp: '208.67.220.123',
      description: 'OpenDNS com proteção adicional de rede',
    ),
    DnsProvider(
      name: 'Hurricane Electric',
      primaryIp: '74.82.42.42',
      secondaryIp: '74.82.42.42',
      description: 'Backbone internacional Tier-1 muito usado para rotas',
    ),
    DnsProvider(
      name: 'UltraDNS (Neustar)',
      primaryIp: '156.154.70.1',
      secondaryIp: '156.154.71.1',
      description: 'DNS corporativo Anycast de alta disponibilidade',
    ),
    DnsProvider(
      name: 'UltraDNS Security',
      primaryIp: '156.154.70.2',
      secondaryIp: '156.154.71.2',
      description: 'UltraDNS com proteção contra ameaças',
    ),
    DnsProvider(
      name: 'Yandex DNS',
      primaryIp: '77.88.8.8',
      secondaryIp: '77.88.8.1',
      description: 'Rede global com boa resposta em servidores europeus',
    ),
    DnsProvider(
      name: 'AliDNS',
      primaryIp: '223.5.5.5',
      secondaryIp: '223.6.6.6',
      description: 'Alta performance para rotas asiáticas',
    ),
  ];

  Future<DnsResult> benchmarkProvider(
    DnsProvider provider, {
    int attempts = 4,
    Duration timeout = const Duration(seconds: 2),
  }) async {
    final samples = <int>[];

    for (var i = 0; i < attempts; i++) {
      final sw = Stopwatch()..start();
      Socket? socket;
      try {
        socket = await Socket.connect(
          provider.primaryIp,
          53,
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
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }

    final loss = ((attempts - samples.length) / attempts) * 100.0;
    return DnsResult(
      provider: provider,
      avgMs: samples.isEmpty
          ? null
          : samples.reduce((a, b) => a + b) / samples.length,
      minMs: samples.isEmpty ? null : samples.reduce((a, b) => a < b ? a : b),
      maxMs: samples.isEmpty ? null : samples.reduce((a, b) => a > b ? a : b),
      packetLossPercent: loss,
    );
  }

  /// Codifica um script PowerShell em UTF-16LE Base64 para -EncodedCommand (evita qualquer erro de aspas).
  String _encodePsScript(String script) {
    final bytes = <int>[];
    for (final unit in script.codeUnits) {
      bytes.add(unit & 0xFF);
      bytes.add((unit >> 8) & 0xFF);
    }
    return base64Encode(bytes);
  }

  Future<ProcessResult> _runElevatedPs(String innerScript) {
    final encoded = _encodePsScript(innerScript);
    final launcher =
        "\$p = Start-Process powershell.exe -Verb RunAs -PassThru -Wait -WindowStyle Hidden "
        "-ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-EncodedCommand','$encoded'); "
        'exit \$p.ExitCode';
    return Process.run('powershell.exe', ['-NoProfile', '-Command', launcher]);
  }

  /// Aplica o DNS escolhido em todos os adaptadores de rede ativos no Windows
  /// solicitando elevação padrão (UAC) e limpando o cache DNS.
  Future<DnsApplyResult> applyDnsWindows(DnsProvider provider) async {
    if (!Platform.isWindows) {
      return DnsApplyResult(
        success: false,
        message:
            'No celular, configure o DNS manualmente nas configurações de rede: ${provider.primaryIp} / ${provider.secondaryIp}.',
      );
    }

    final innerScript = '''
\$adapters = Get-NetAdapter | Where-Object { \$_.Status -eq 'Up' -and \$_.HardwareInterface -eq \$true }
if (-not \$adapters) {
  \$adapters = Get-NetAdapter | Where-Object { \$_.Status -eq 'Up' }
}
foreach (\$a in \$adapters) {
  Set-DnsClientServerAddress -InterfaceIndex \$a.ifIndex -ServerAddresses @('${provider.primaryIp}','${provider.secondaryIp}')
}
Clear-DnsClientCache
''';

    try {
      final result = await _runElevatedPs(innerScript);
      if (result.exitCode == 0) {
        return DnsApplyResult(
          success: true,
          message:
              'DNS ${provider.name} (${provider.primaryIp} / ${provider.secondaryIp}) aplicado com sucesso e cache limpo!',
        );
      }
      final err = result.stderr.toString().trim();
      return DnsApplyResult(
        success: false,
        message: err.isNotEmpty
            ? 'Não foi possível aplicar o DNS: $err'
            : 'A alteração de DNS foi cancelada no aviso de administrador.',
      );
    } catch (e) {
      return DnsApplyResult(
        success: false,
        message: 'Erro ao aplicar DNS: $e',
      );
    }
  }

  /// Restaura o DNS automático (DHCP do roteador/operadora) nos adaptadores ativos.
  Future<DnsApplyResult> resetDnsWindows() async {
    if (!Platform.isWindows) {
      return const DnsApplyResult(
        success: false,
        message: 'Restauração automática disponível apenas no Windows.',
      );
    }

    const innerScript = '''
\$adapters = Get-NetAdapter | Where-Object { \$_.Status -eq 'Up' -and \$_.HardwareInterface -eq \$true }
if (-not \$adapters) {
  \$adapters = Get-NetAdapter | Where-Object { \$_.Status -eq 'Up' }
}
foreach (\$a in \$adapters) {
  Set-DnsClientServerAddress -InterfaceIndex \$a.ifIndex -ResetServerAddresses
}
Clear-DnsClientCache
''';

    try {
      final result = await _runElevatedPs(innerScript);
      if (result.exitCode == 0) {
        return const DnsApplyResult(
          success: true,
          message: 'DNS restaurado para o padrão automático (DHCP) com sucesso!',
        );
      }
      final err = result.stderr.toString().trim();
      return DnsApplyResult(
        success: false,
        message: err.isNotEmpty
            ? 'Não foi possível restaurar o DNS: $err'
            : 'A restauração de DNS foi cancelada no aviso de administrador.',
      );
    } catch (e) {
      return DnsApplyResult(
        success: false,
        message: 'Erro ao restaurar DNS: $e',
      );
    }
  }
}
