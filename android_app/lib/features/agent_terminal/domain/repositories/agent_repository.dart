import '../../../../core/error/failure.dart';
import '../../../../core/error/result.dart';
import '../entities/agent_event.dart';

abstract interface class AgentRepository {
  Stream<AgentEvent> watchEventStream();

  Future<Result<String, Failure>> runGoal(String goal);

  Future<Result<String, Failure>> triggerRedTeam(RedTeamScenario scenario);

  Future<Result<String, Failure>> resolveEscalation({
    required EscalationRequest request,
    required bool approve,
  });
}
