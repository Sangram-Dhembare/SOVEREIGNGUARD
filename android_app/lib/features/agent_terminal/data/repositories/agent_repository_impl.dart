import '../../../../core/error/failure.dart';
import '../../../../core/error/result.dart';
import '../../../../core/network/bridge_api_client.dart';
import '../../../../core/network/websocket_client.dart';
import '../../domain/entities/agent_event.dart';
import '../../domain/repositories/agent_repository.dart';
import '../models/agent_event_dto.dart';

class AgentRepositoryImpl implements AgentRepository {
  const AgentRepositoryImpl({
    required this._bridgeApi,
    required this._wsClient,
  });

  final BridgeApiClient _bridgeApi;
  final WebSocketClient _wsClient;

  @override
  Stream<AgentEvent> watchEventStream() {
    return _wsClient.connect().map(AgentEventDto.fromJson);
  }

  @override
  Future<Result<String, Failure>> runGoal(String goal) async {
    final trimmed = goal.trim();
    if (trimmed.isEmpty) {
      return const Err(ValidationFailure('Please enter a goal for the agent.'));
    }
    final res = await _bridgeApi.postJson(
      '/agent/run',
      body: <String, dynamic>{'goal': trimmed},
    );
    return res.map((json) => (json['summary'] as String?) ?? 'Agent finished.');
  }

  @override
  Future<Result<String, Failure>> triggerRedTeam(RedTeamScenario scenario) async {
    final res = await _bridgeApi.postJson(
      '/agent/red-team',
      body: <String, dynamic>{'scenario': scenario.apiValue},
    );
    return res.map((json) => (json['summary'] as String?) ?? 'Red-Team drill finished.');
  }

  @override
  Future<Result<String, Failure>> resolveEscalation({
    required EscalationRequest request,
    required bool approve,
  }) async {
    final res = await _bridgeApi.postJson(
      '/escalations/${request.proposalId}/resolve',
      body: <String, dynamic>{
        'approve': approve,
        'calldataHex': request.calldataHex,
      },
    );
    return res.map((json) => (json['txHash'] as String?) ?? '');
  }
}
