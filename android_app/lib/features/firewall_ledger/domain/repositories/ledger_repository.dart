import '../../../../core/error/failure.dart';
import '../../../../core/error/result.dart';
import '../entities/firewall_record.dart';

abstract interface class LedgerRepository {
  Future<Result<List<FirewallRecord>, Failure>> fetchLedger();
}
