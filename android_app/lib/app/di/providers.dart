import 'dart:async';
import 'dart:io' show Platform;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/env_config.dart';
import '../../core/crypto/attestation_hasher.dart';
import '../../core/error/result.dart';
import '../../core/network/bridge_api_client.dart';
import '../../core/network/safe_url_launcher.dart';
import '../../core/network/tachi_rpc_client.dart';

const String optionalLanBridgeUrl = String.fromEnvironment('BRIDGE_LAN_URL');

/// Candidate Agent Bridge URLs in priority order for auto-discovery.
final bridgeCandidateUrlsProvider = Provider<List<String>>((ref) {
  final envDefault = EnvConfig.fromEnvironment().bridgeBaseUrl;
  return <String>{
    envDefault,
    'http://10.0.2.2:8080',
    'http://127.0.0.1:8080',
    if (optionalLanBridgeUrl.isNotEmpty) optionalLanBridgeUrl,
  }.toList();
});

/// Probes candidate Agent Bridge URLs via `/health` and returns the first healthy URL.
final bridgeProbeProvider =
    Provider<Future<String?> Function(List<String> candidates)>((ref) {
  return (List<String> candidates) async {
    if (!kIsWeb && Platform.environment['FLUTTER_TEST'] == 'true') {
      return null;
    }
    final probeDio = Dio(
      BaseOptions(
        connectTimeout: const Duration(milliseconds: 2200),
        receiveTimeout: const Duration(milliseconds: 3000),
      ),
    );
    try {
      for (final candidate in candidates) {
        if (!SafeUrlLauncher.isValidBridgeBaseUrl(candidate)) continue;
        try {
          final res = await probeDio.get<Map<String, dynamic>>('$candidate/health');
          if (res.statusCode == 200 && res.data?['ok'] == true) {
            return candidate;
          }
        } catch (_) {
          // Try next candidate
        }
      }
      return null;
    } finally {
      probeDio.close();
    }
  };
});

/// Holds runtime-overridable Bridge Base URL (validated for local/HTTPS safety).
class BridgeEndpointNotifier extends Notifier<String> {
  @override
  String build() => EnvConfig.fromEnvironment().bridgeBaseUrl;

  bool setEndpoint(String rawUrl) {
    final trimmed = rawUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (!SafeUrlLauncher.isValidBridgeBaseUrl(trimmed)) {
      return false;
    }
    state = trimmed;
    return true;
  }

  /// Probes local Emulator / USB (`adb reverse`) / LAN endpoints and switches to a live bridge.
  Future<String?> autoDetect({bool excludeCurrent = false}) async {
    final current = state;
    final rawCandidates = <String>[
      if (!excludeCurrent) current,
      ...ref.read(bridgeCandidateUrlsProvider),
    ];
    final unique = <String>{
      for (final url in rawCandidates)
        if (!excludeCurrent || url != current) url,
    }.toList();

    final probe = ref.read(bridgeProbeProvider);
    final found = await probe(unique);
    if (found != null && found != state) {
      setEndpoint(found);
    }
    return found;
  }
}

final bridgeEndpointProvider =
    NotifierProvider<BridgeEndpointNotifier, String>(
  BridgeEndpointNotifier.new,
);

final envConfigProvider = Provider<EnvConfig>((ref) {
  final base = EnvConfig.fromEnvironment();
  final activeBridge = ref.watch(bridgeEndpointProvider);
  final wsUrl = activeBridge.startsWith('https://')
      ? '${activeBridge.replaceFirst('https://', 'wss://')}/ws'
      : '${activeBridge.replaceFirst('http://', 'ws://')}/ws';
  return EnvConfig(
    bridgeBaseUrl: activeBridge,
    bridgeWsUrl: wsUrl,
    tachiRpcBaseUrl: base.tachiRpcBaseUrl,
    tachiExplorerBaseUrl: base.tachiExplorerBaseUrl,
    tachiFaucetUrl: base.tachiFaucetUrl,
    tachiChainIdHex: base.tachiChainIdHex,
  );
});

final dioProvider = Provider<Dio>((ref) {
  return Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 120),
    ),
  );
});

final attestationHasherProvider = Provider<AttestationHasher>((ref) {
  return const AttestationHasher();
});

final tachiRpcClientProvider = Provider<TachiRpcClient>((ref) {
  final config = ref.watch(envConfigProvider);
  final dio = ref.watch(dioProvider);
  return TachiRpcClient(dio: dio, baseUrl: config.tachiRpcBaseUrl);
});

final bridgeApiClientProvider = Provider<BridgeApiClient>((ref) {
  final config = ref.watch(envConfigProvider);
  final dio = ref.watch(dioProvider);
  return BridgeApiClient(dio: dio, baseUrl: config.bridgeBaseUrl);
});

/// Tracks whether the user has dismissed the single-page quick guide in this session.
class OnboardingCompletedNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void markCompleted() => state = true;

  void showAgain() => state = false;
}

final onboardingCompletedProvider =
    NotifierProvider<OnboardingCompletedNotifier, bool>(
  OnboardingCompletedNotifier.new,
);

/// Fetches live Tachi Signet daemon status (`tachi_status`) for header health.
final tachiStatusProvider = FutureProvider<TachiNodeStatus>((ref) async {
  final client = ref.watch(tachiRpcClientProvider);
  final result = await client.getStatus();
  return switch (result) {
    Success(value: final status) => status,
    Err(error: final failure) => throw failure,
  };
});
