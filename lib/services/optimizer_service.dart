import 'dart:async';
import 'dart:convert';
import 'dart:io';

class OptimizeResult {
  final bool success;
  final String message;

  const OptimizeResult({required this.success, required this.message});
}

class TraceHop {
  final int hopNumber;
  final String host;
  final int? avgMs;
  final bool timedOut;

  const TraceHop({
    required this.hopNumber,
    required this.host,
    required this.avgMs,
    required this.timedOut,
  });
}

class OptimizerService {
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

  /// Ativa o Modo Jogo 1-Clique no Windows:
  /// 1. Plano de energia Alto Desempenho
  /// 2. Modo de Jogo nativo do Windows (GameMode)
  /// 3. Limpeza do cache DNS
  /// 4. Otimização segura de RSS/AutoTuning TCP
  Future<OptimizeResult> enableGameModeWindows() async {
    if (!Platform.isWindows) {
      return const OptimizeResult(
        success: false,
        message: 'O Modo Jogo 1-Clique é exclusivo para Windows.',
      );
    }

    const innerScript = r'''
powercfg /setactive 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c 2>$null
if (-not (Test-Path "HKCU:\Software\Microsoft\GameBar")) {
  New-Item -Path "HKCU:\Software\Microsoft\GameBar" -Force | Out-Null
}
Set-ItemProperty -Path "HKCU:\Software\Microsoft\GameBar" -Name "AllowAutoGameMode" -Value 1 -Type DWord -Force
Set-ItemProperty -Path "HKCU:\Software\Microsoft\GameBar" -Name "AutoGameModeEnabled" -Value 1 -Type DWord -Force
netsh int tcp set global rss=enabled 2>$null
netsh int tcp set global autotuninglevel=normal 2>$null
Clear-DnsClientCache
''';

    try {
      final result = await _runElevatedPs(innerScript);
      if (result.exitCode == 0) {
        return const OptimizeResult(
          success: true,
          message:
              'Modo Jogo ativado! Energia em Alto Desempenho, Game Mode ligado, TCP otimizado e cache DNS limpo.',
        );
      }
      return const OptimizeResult(
        success: false,
        message:
            'A otimização foi cancelada no aviso de administrador do Windows.',
      );
    } catch (e) {
      return OptimizeResult(
        success: false,
        message: 'Erro ao ativar Modo Jogo: $e',
      );
    }
  }

  /// Libera memória RAM em espera (working sets de processos ociosos) usando a API nativa psapi.dll do Windows.
  Future<OptimizeResult> clearMemoryCacheWindows() async {
    if (!Platform.isWindows) {
      return const OptimizeResult(
        success: false,
        message: 'A limpeza de cache de memória é exclusiva para Windows.',
      );
    }

    const innerScript = r'''
$before = (Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory
$sig = '[DllImport("psapi.dll")] public static extern bool EmptyWorkingSet(IntPtr hProcess);'
$type = Add-Type -MemberDefinition $sig -Name 'RamCleaner' -Namespace 'Win32' -PassThru
Get-Process | ForEach-Object {
  try { [void]$type::EmptyWorkingSet($_.Handle) } catch {}
}
[System.GC]::Collect()
Start-Sleep -Milliseconds 300
$after = (Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory
$freedMb = [Math]::Max(0, [Math]::Round(($after - $before) / 1024, 0))
Write-Output "FREED_MB=$freedMb"
''';

    try {
      final result = await _runElevatedPs(innerScript);
      if (result.exitCode == 0) {
        return const OptimizeResult(
          success: true,
          message:
              'Cache de memória RAM limpo com sucesso! Processos ociosos liberaram memória para seus jogos.',
        );
      }
      return const OptimizeResult(
        success: false,
        message:
            'A limpeza de memória foi cancelada no aviso de administrador.',
      );
    } catch (e) {
      return OptimizeResult(
        success: false,
        message: 'Erro ao limpar memória RAM: $e',
      );
    }
  }

  /// Restaura o plano de energia Equilibrado e limpa o cache DNS.
  Future<OptimizeResult> restoreBalancedWindows() async {
    if (!Platform.isWindows) {
      return const OptimizeResult(
        success: false,
        message: 'Restauração disponível apenas no Windows.',
      );
    }

    const innerScript = r'''
powercfg /setactive 381b4222-f694-41f0-9685-ff5bb260df2e 2>$null
Clear-DnsClientCache
''';

    try {
      final result = await _runElevatedPs(innerScript);
      if (result.exitCode == 0) {
        return const OptimizeResult(
          success: true,
          message: 'Windows restaurado para o modo Equilibrado padrão!',
        );
      }
      return const OptimizeResult(
        success: false,
        message:
            'A restauração foi cancelada no aviso de administrador do Windows.',
      );
    } catch (e) {
      return OptimizeResult(
        success: false,
        message: 'Erro ao restaurar padrão: $e',
      );
    }
  }

  /// Executa um Traceroute (tracert) rápido no Windows para localizar gargalos na rota.
  Future<List<TraceHop>> runTraceroute(String host, {int maxHops = 12}) async {
    if (!Platform.isWindows) {
      return const [];
    }

    try {
      final result = await Process.run(
        'tracert',
        ['-d', '-h', '$maxHops', '-w', '1000', host],
      ).timeout(const Duration(seconds: 25));

      final output = result.stdout.toString();
      final lines = const LineSplitter().convert(output);
      final hops = <TraceHop>[];
      final hopRegex = RegExp(r'^\s*(\d+)\s+(.+)$');
      final msRegex = RegExp(r'<?(\d+)\s*ms', caseSensitive: false);
      final ipRegex = RegExp(r'(\d{1,3}(?:\.\d{1,3}){3}|[0-9a-fA-F:]{4,})');

      for (final line in lines) {
        final match = hopRegex.firstMatch(line);
        if (match == null) continue;

        final hopNum = int.tryParse(match.group(1) ?? '');
        final rest = match.group(2) ?? '';
        if (hopNum == null) continue;

        final msMatches = msRegex
            .allMatches(rest)
            .map((m) => int.tryParse(m.group(1) ?? ''))
            .whereType<int>()
            .toList();

        final ipMatches = ipRegex.allMatches(rest).toList();
        final ip = ipMatches.isNotEmpty ? ipMatches.last.group(1)! : '*';

        final timedOut = msMatches.isEmpty && ip == '*';
        final avgMs = msMatches.isEmpty
            ? null
            : (msMatches.reduce((a, b) => a + b) / msMatches.length).round();

        hops.add(
          TraceHop(
            hopNumber: hopNum,
            host: timedOut ? 'Sem resposta (firewall/roteador)' : ip,
            avgMs: avgMs,
            timedOut: timedOut,
          ),
        );
      }
      return hops;
    } catch (_) {
      return const [];
    }
  }
}
