import 'package:url_launcher/url_launcher.dart';

/// Strict allowlist URL launcher preventing arbitrary scheme or untrusted host redirects.
class SafeUrlLauncher {
  const SafeUrlLauncher._();

  static const Set<String> trustedHosts = <String>{
    'signet.tachibtcscan.com',
    'faucet.tachibtc.com',
    'docs.tachibtc.com',
    'mcp-signet.tachibtc.com',
    'vault.tachibtc.com',
  };

  static bool isTrustedHttpsUrl(String rawUrl) {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || uri.scheme.toLowerCase() != 'https') return false;
    return trustedHosts.contains(uri.host.toLowerCase());
  }

  /// Validates that [url] is a permitted local/private dev bridge URL or HTTPS remote URL.
  static bool isValidBridgeBaseUrl(String rawUrl) {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || uri.host.isEmpty) return false;
    final scheme = uri.scheme.toLowerCase();
    if (scheme == 'https') return true;
    if (scheme != 'http') return false;

    final host = uri.host.toLowerCase();
    if (host == '127.0.0.1' || host == 'localhost' || host == '10.0.2.2') {
      return true;
    }
    final parts = host.split('.');
    if (parts.length == 4) {
      final a = int.tryParse(parts[0]) ?? -1;
      final b = int.tryParse(parts[1]) ?? -1;
      if (a == 10) return true;
      if (a == 192 && b == 168) return true;
      if (a == 172 && b >= 16 && b <= 31) return true;
    }
    return false;
  }

  static Future<bool> openTrustedUrl(String rawUrl) async {
    if (!isTrustedHttpsUrl(rawUrl)) return false;
    return launchUrl(
      Uri.parse(rawUrl.trim()),
      mode: LaunchMode.externalApplication,
    );
  }
}
