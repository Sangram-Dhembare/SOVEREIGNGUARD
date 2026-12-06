import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sovereign_guard/core/error/failure.dart';
import 'package:sovereign_guard/core/network/tachi_rpc_client.dart';

class _StubHttpAdapter implements HttpClientAdapter {
  _StubHttpAdapter(this._handler);

  final ResponseBody Function(RequestOptions options) _handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return _handler(options);
  }
}

void main() {
  test('TachiRpcClient.getStatus parses Tachi /tachi_status payload', () async {
    final dio = Dio()
      ..httpClientAdapter = _StubHttpAdapter((options) {
        expect(options.path, endsWith('/tachi_status'));
        final payload = jsonEncode({
          'jsonrpc': '2.0',
          'id': -1,
          'result': {
            'node_info': {'network': 'tachi-signet-1', 'moniker': 'vm-node-testnet-1'},
            'sync_info': {
              'latest_block_height': '12345',
              'latest_block_hash': 'ABCD',
              'catching_up': false,
            },
          },
        });
        return ResponseBody.fromString(
          payload,
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });

    final client = TachiRpcClient(
      dio: dio,
      baseUrl: 'https://rpc-signet.tachibtc.com',
    );
    final res = await client.getStatus();

    expect(res.isSuccess, isTrue);
    expect(res.valueOrNull?.network, 'tachi-signet-1');
    expect(res.valueOrNull?.latestBlockHeight, 12345);
  });

  test('TachiRpcClient.getStatus maps RPC error to RpcFailure', () async {
    final dio = Dio()
      ..httpClientAdapter = _StubHttpAdapter((_) {
        return ResponseBody.fromString(
          jsonEncode({'error': {'code': -32000, 'message': 'bad'}}),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });

    final client = TachiRpcClient(
      dio: dio,
      baseUrl: 'https://rpc-signet.tachibtc.com',
    );
    final res = await client.getStatus();

    expect(res.isError, isTrue);
    expect(res.errorOrNull, isA<RpcFailure>());
  });
}
