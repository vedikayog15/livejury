import '../models/models.dart';

abstract class JuryRepository {
  bool get isDemo;
  Stream<void> get passwordRecoveryEvents;
  Stream<void> get signedInEvents;
  Future<void> updatePassword(String password);
  String? get currentUserId;
  Future<PlayerData> signIn({
    String? email,
    String? password,
    String? name,
    bool create = false,
  });
  Future<void> resetPassword(String email);
  Future<void> resendConfirmation(String email);
  Future<void> verifySignupCode(String email, String code);
  Future<void> verifyRecoveryCode(String email, String code);
  Future<PlayerData> loadPlayer();
  Future<void> savePlayer(PlayerData player);
  Future<List<CaseFile>> loadCases();
  Future<JuryRound> openRoom(
    String caseId, {
    bool private = false,
    String? code,
  });
  Future<JuryRound> refreshRoom(String id);
  Future<void> leaveRoom(String id);
  Future<void> startRoom(String id);
  Future<void> review(String roomId, String exhibitId);
  Future<void> vote(
    String roomId,
    Decision decision, {
    bool finalVote = false,
    String reason = '',
  });
  Future<void> beginFinalVote(String roomId);
  Future<void> sendMessage(String roomId, String body, String? exhibitId);
  Future<void> reportMessage(String roomId, String messageId);
  Future<List<RankingEntry>> rankings();
  Stream<void> watchRoom(String id);
  Future<void> signOut();

  /// Solo play: a verdict on any case, today's daily case, or the daily mini
  /// (key `mini:<id>`). Returns how everyone has voted, including this one.
  Future<SoloResult> submitSolo(
    String caseKey,
    Decision decision, {
    String reason = '',
    int reviewed = 0,
  });
  Future<CaseSplit> caseSplit(String caseKey);
  Future<MiniCase> todayMini();
  Future<List<League>> leagues();
  Future<String> createLeague(String name);
  Future<void> joinLeague(String code);
  Future<void> leaveLeague(String id);
  Future<void> deleteAccount();
  void dispose();
}
