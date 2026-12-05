import 'package:dio/dio.dart';

import '../error/failure.dart';
import '../error/result.dart';

/// Snapshot of Tachi daemon node health returned by `/tachi_status`.
class TachiNodeStatus {
  const TachiNodeStatus({
    required this.network,
    required this.moniker,
    required this.latestBlockHeight,
    required this.latestBlockHash,
    required this.catchingUp,
  });

  factory TachiNodeStatus.fromJson(Map<String, dynamic> json) {
    final result = (json['result'] as Map<String, dynamic>?) ?? json;
    final nodeInfo = (result['node_info'] as Map<String, dynamic>?) ?? const {};
    final syncInfo = (result['sync_info'] as Map<String, dynamic>?) ?? const {};

    return TachiNodeStatus(
      network: (nodeInfo['network'] as String?) ?? 'unknown',
      moniker: (nodeInfo['moniker'] as String?) ?? 'unknown',
      latestBlockHeight:
          int.tryParse('${syncInfo['latest_block_height'] ?? '0'}') ?? 0,
      latestBlockHash: (syncInfo['latest_block_hash'] as String?) ?? '',
      catchingUp: (syncInfo['catching_up'] as bool?) ?? false,
    );
  }

  final String network;
  final String moniker;
  final int latestBlockHeight;
  final String latestBlockHash;
  final bool catchingUp;
}

/// Read-only client for Tachi's Signet/Regtest daemon RPC endpoints (`docs.tachibtc.com`).
class TachiRpcClient {
  TachiRpcClient({required this._dio, required String baseUrl})
      : _baseUrl = baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl;

  final Dio _dio;
  final String _baseUrl;

  /// Fetches live node status and latest block height via `GET /tachi_status`.
  Future<Result<TachiNodeStatus, Failure>> getStatus() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '$_baseUrl/tachi_status',
      );
      final data = response.data;
      if (data == null) {
        return const Err(RpcFailure('Empty response from /tachi_status'));
      }
      if (data['error'] != null) {
        return Err(RpcFailure('Tachi RPC error: ${data['error']}'));
      }
      return Success(TachiNodeStatus.fromJson(data));
    } on DioException catch (e) {
      return Err(
        NetworkFailure(
          e.message ?? 'Failed to reach Tachi RPC',
          code: e.response?.statusCode?.toString(),
          cause: e,
        ),
      );
    } catch (e) {
      return Err(UnexpectedFailure('Unexpected RPC parse error: $e', cause: e));
    }
  }

  /// Executes a read-only SatVM EVM simulation via Tachi JSON-RPC `evm_call`.
  Future<Result<Map<String, dynamic>, Failure>> evmCall({
    required String to,
    required String data,
    String? from,
  }) async {
    return _postJsonRpc(
      method: 'evm_call',
      params: <String, dynamic>{
        'from': ?from,
        'to': to,
        'data': data,
      },
    );
  }

  Future<Result<Map<String, dynamic>, Failure>> _postJsonRpc({
    required String method,
    required Object params,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        _baseUrl,
        data: <String, dynamic>{
          'jsonrpc': '2.0',
          'id': 1,
          'method': method,
          'params': params,
        },
      );
      final body = response.data;
      if (body == null) {
        return Err(RpcFailure('Empty JSON-RPC response for $method'));
      }
      if (body['error'] != null) {
        return Err(RpcFailure('Tachi RPC $method error: ${body['error']}'));
      }
      final result = body['result'];
      if (result is Map<String, dynamic>) {
        return Success(result);
      }
      return Success(<String, dynamic>{'result': result});
    } on DioException catch (e) {
      return Err(
        NetworkFailure(
          e.message ?? 'JSON-RPC call $method failed',
          code: e.response?.statusCode?.toString(),
          cause: e,
        ),
      );
    } catch (e) {
      return Err(UnexpectedFailure('Unexpected error in $method: $e', cause: e));
    }
  }
}
