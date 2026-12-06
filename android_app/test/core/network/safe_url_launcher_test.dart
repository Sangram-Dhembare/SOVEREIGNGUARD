import 'package:flutter_test/flutter_test.dart';
import 'package:sovereign_guard/core/network/safe_url_launcher.dart';

void main() {
  group('SafeUrlLauncher Security Checks', () {
    test('allows only trusted HTTPS Tachi hosts', () {
      expect(
        SafeUrlLauncher.isTrustedHttpsUrl(
          'https://signet.tachibtcscan.com/tx/b8c2c4e9',
        ),
        isTrue,
      );
      expect(
        SafeUrlLauncher.isTrustedHttpsUrl('https://faucet.tachibtc.com/signet'),
        isTrue,
      );

      // Reject cleartext HTTP, custom schemes, and lookalike phishing domains
      expect(
        SafeUrlLauncher.isTrustedHttpsUrl('http://signet.tachibtcscan.com/tx/1'),
        isFalse,
      );
      expect(
        SafeUrlLauncher.isTrustedHttpsUrl('intent://scan/#Intent;end'),
        isFalse,
      );
      expect(
        SafeUrlLauncher.isTrustedHttpsUrl('javascript:alert(1)'),
        isFalse,
      );
      expect(
        SafeUrlLauncher.isTrustedHttpsUrl(
          'https://signet.tachibtcscan.com.evil.com/tx/1',
        ),
        isFalse,
      );
    });

    test('permits local/LAN bridge HTTP or HTTPS and blocks public HTTP', () {
      expect(
        SafeUrlLauncher.isValidBridgeBaseUrl('http://127.0.0.1:8080'),
        isTrue,
      );
      expect(
        SafeUrlLauncher.isValidBridgeBaseUrl('http://10.0.2.2:8080'),
        isTrue,
      );
      expect(
        SafeUrlLauncher.isValidBridgeBaseUrl('http://10.0.0.42:8080'),
        isTrue,
      );
      expect(
        SafeUrlLauncher.isValidBridgeBaseUrl('http://192.168.1.42:8080'),
        isTrue,
      );
      expect(
        SafeUrlLauncher.isValidBridgeBaseUrl('https://bridge.example.com'),
        isTrue,
      );

      expect(
        SafeUrlLauncher.isValidBridgeBaseUrl('http://evil.com:8080'),
        isFalse,
      );
      expect(
        SafeUrlLauncher.isValidBridgeBaseUrl('file:///etc/passwd'),
        isFalse,
      );
    });
  });
}
