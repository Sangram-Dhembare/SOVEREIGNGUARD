import '../../../../core/error/failure.dart';
import '../../../../core/error/result.dart';
import '../../../../core/network/bridge_api_client.dart';
import '../../domain/entities/firewall_record.dart';
import '../../domain/repositories/ledger_repository.dart';
import '../models/firewall_record_dto.dart';

class LedgerRepositoryImpl implements LedgerRepository {
  const LedgerRepositoryImpl({required this._bridgeApi});

  final BridgeApiClient _bridgeApi;

  @override
  Future<Result<List<FirewallRecord>, Failure>> fetchLedger() async {
    final res = await _bridgeApi.getJson('/ledger');
    return res.map((json) {
      final rawItems = (json['items'] as List<dynamic>?) ?? const [];
      return rawItems
          .whereType<Map<String, dynamic>>()
          .map(FirewallRecordDto.fromJson)
          .toList(growable: false);
    });
  }
}
