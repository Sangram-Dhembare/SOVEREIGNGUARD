/// Environment and network endpoints configuration for Tachi Signet and the local Agent Bridge.
class EnvConfig {
  const EnvConfig({
    required this.bridgeBaseUrl,
    required this.bridgeWsUrl,
    required this.tachiRpcBaseUrl,
    required this.tachiExplorerBaseUrl,
    required this.tachiFaucetUrl,
    required this.tachiChainIdHex,
  });

  /// Creates [EnvConfig] from `--dart-define` values with Android Emulator defaults.
  factory EnvConfig.fromEnvironment() {
    return const EnvConfig(
      bridgeBaseUrl: String.fromEnvironment(
        'BRIDGE_BASE_URL',
        defaultValue: 'http://10.0.2.2:8080',
      ),
      bridgeWsUrl: String.fromEnvironment(
        'BRIDGE_WS_URL',
        defaultValue: 'ws://10.0.2.2:8080/ws',
      ),
      tachiRpcBaseUrl: String.fromEnvironment(
        'TACHI_RPC_URL',
        defaultValue: 'https://rpc-signet.tachibtc.com',
      ),
      tachiExplorerBaseUrl: String.fromEnvironment(
        'TACHI_EXPLORER_URL',
        defaultValue: 'https://signet.tachibtcscan.com',
      ),
      tachiFaucetUrl: String.fromEnvironment(
        'TACHI_FAUCET_URL',
        defaultValue: 'https://faucet.tachibtc.com/signet',
      ),
      tachiChainIdHex: String.fromEnvironment(
        'TACHI_CHAIN_ID',
        defaultValue: '0x54434849',
      ),
    );
  }

  final String bridgeBaseUrl;
  final String bridgeWsUrl;
  final String tachiRpcBaseUrl;
  final String tachiExplorerBaseUrl;
  final String tachiFaucetUrl;
  final String tachiChainIdHex;

  /// Builds a direct Tachi Signet Explorer transaction URL.
  String explorerTxUrl(String txHash) {
    final normalized = txHash.startsWith('0x') ? txHash.substring(2) : txHash;
    return '$tachiExplorerBaseUrl/tx/$normalized';
  }
}
