# Game Ping Analyzer

[![Baixar para Windows](https://img.shields.io/badge/BAIXAR%20PARA%20WINDOWS-GamePingAnalyzer--Windows.zip%20(13.5%20MB)-2EA043?style=for-the-badge&logo=windows&logoColor=white)](https://github.com/EmanuelZl/game-ping-analyzer/releases/download/v1.0.0/GamePingAnalyzer-Windows.zip)
[![Patrocinar via Pix](https://img.shields.io/badge/%E2%9D%A4%EF%B8%8F%20PATROCINAR-VIA%20PIX-DB61A2?style=for-the-badge)](https://github.com/EmanuelZl/game-ping-analyzer#-patroc%C3%ADnio--doa%C3%A7%C3%A3o-pix)

> **Download rápido (não precisa instalar):** clique no botão verde acima para baixar **`GamePingAnalyzer-Windows.zip`**, extraia a pasta e abra **`GamePingAnalyzer.exe`**.

Aplicativo multiplataforma em **Flutter** (Windows, Android e iOS) com visual futurista **Bento Neon**, desenvolvido para medir ping real, jitter, perda de pacotes, analisar rotas e otimizar a conexão para jogos online.

---

## Funcionalidades

### 1. Biblioteca de Jogos & Análise de Servidores
Mede a latência TCP real, **jitter (oscilação)**, **perda de pacotes** e **qualidade geral da rota** em múltiplas regiões, ordenando automaticamente do servidor mais rápido para o mais lento:
- **League of Legends** (BR São Paulo, LAS, LAN, NA, EUW, KR)
- **Dota 2** (Brasil, US East, US West, Europa Oeste, SEA)
- **Valorant** (São Paulo, Miami, NA, Frankfurt, Tóquio)
- **Counter-Strike 2 (CS2)** (Brasil GRU, EUA Leste, EUA Centro, Europa Central)
- **Fortnite** (Brasil, NA-East, NA-Central, Europa, Ásia)

### 2. Benchmark de 25 Servidores DNS + Aplicação em 1 Clique
Testa **25 servidores DNS públicos em paralelo** (Cloudflare, Cloudflare Security, Cloudflare Family, Google Public DNS, Quad9, Quad9 ECS, Quad9 Unsecured, OpenDNS, OpenDNS FamilyShield, AdGuard, AdGuard Unfiltered, Level3/Lumen, NextDNS, CleanBrowsing, Control D, Gcore Gaming DNS, DNS.SB, Verisign, Comodo, Mullvad, Hurricane Electric, UltraDNS, UltraDNS Security, Yandex e AliDNS):
- Ordena automaticamente do mais rápido para o mais lento na sua rede.
- **Aplicar em 1 clique (Windows):** configura o DNS primário e secundário nos adaptadores de rede ativos e limpa o cache DNS (`Clear-DnsClientCache`).
- **Restaurar Padrão:** volta o DNS para o modo automático (DHCP da operadora/roteador) com 1 clique.
- **+ Adicionar DNS:** permite cadastrar e testar qualquer IP de DNS personalizado direto no aplicativo.

### 3. Modo Jogo 1-Clique (Windows)
Localizado na aba **Otimizar**, aplica ajustes nativos, seguros e 100% reversíveis no Windows:
- **Energia em Alto Desempenho:** impede redução de clock da CPU e economia na placa de rede durante partidas.
- **Windows Game Mode:** ativa o Modo de Jogo nativo do Windows para priorizar recursos do jogo.
- **Otimização TCP (RSS & Auto-Tuning):** melhora a distribuição de pacotes de rede entre os núcleos da CPU.
- **Limpeza de Cache DNS:** remove entradas antigas para aplicar imediatamente as rotas mais rápidas.
- **Botão Restaurar:** retorna o Windows ao plano de energia Equilibrado quando desejar.

### 4. Limpeza de Cache de Memória (RAM)
Botão **`Limpar RAM`** na aba **Otimizar** que libera memória RAM presa em processos ociosos (*working sets*) utilizando a API nativa `psapi.dll` do Windows, ajudando a reduzir travamentos (*stuttering*) em jogos.

### 5. Traceroute Visual (Análise de Rotas)
Na aba **Otimizar**, o **Traceroute Visual** executa o rastreamento de rota (`tracert`) até o melhor servidor do jogo selecionado:
- Exibe **salto a salto** cada roteador entre o seu PC, sua operadora e o datacenter do jogo.
- Destaca a latência de cada salto para identificar exatamente **onde** ocorre o gargalo ou aumento de ping.

---

## Como usar (Versão Portátil Windows)

1. Acesse a aba **Releases** deste repositório e baixe o arquivo **`GamePingAnalyzer-Windows.zip`** (~13,5 MB).
2. Extraia a pasta **`GamePingAnalyzer-Windows`** (~28,6 MB).
3. Execute **`GamePingAnalyzer.exe`** diretamente — não precisa de instalador.

---

## Como compilar a partir do código-fonte

Pré-requisitos: **Flutter SDK** e (para Windows) **Visual Studio Build Tools com C++**.

```powershell
flutter pub get
flutter test
flutter build windows --release
```

Para gerar o **APK Android**:
```powershell
flutter build apk --release
```

---

## ❤️ Patrocínio / Doação (Pix)

Se este aplicativo ajudou a melhorar o seu ping, você pode patrocinar e apoiar o projeto copiando a chave **Pix** abaixo:

```text
f39d8a4a-5bc6-401a-90d7-753fb3c993ef
```
