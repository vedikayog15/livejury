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
  Future<void> sendMessage(
    String roomId,
    String body,
    String? exhibitId, {
    String? replyTo,
  });

  /// Sets this juror's reaction to a message; null, or the same reaction
  /// again, takes it back.
  Future<void> react(String roomId, String messageId, Reaction? reaction);

  /// Ids of other jurors as they type in a room. Nothing is stored.
  Stream<String> typingIn(String roomId);
  Future<void> announceTyping(String roomId);
  Future<void> reportMessage(String roomId, String messageId);
  Future<List<RankingEntry>> rankings();
  Stream<void> watchRoom(String id);
  Future<void> signOut();

  /// Solo play: a verdict on any case, today's daily case, or the daily mini
  /// (key `mini:<id>`). Returns how everyone has voted, including this one.
  /// [guess] is the share (0–100) the player expects to agree with them;
  /// [game] records how a Holdout went. Neither is trusted for more than a
  /// small guess bonus the server calculates itself.
  Future<SoloResult> submitSolo(
    String caseKey,
    Decision decision, {
    String reason = '',
    int reviewed = 0,
    int? guess,
    Map<String, dynamic>? game,
  });

  /// A second look at a weekly verdict once its late evidence has arrived:
  /// the verdict may change, and the reading earns a small bonus once.
  Future<SoloResult> revisitSolo(
    String caseKey,
    Decision decision, {
    required String reason,
    int reviewed = 0,
    Map<String, dynamic>? game,
  });

  /// The code of this juror's challenge on a case they have decided.
  Future<String> createChallenge(String caseKey);

  /// What a challenge link shows, or null for an unknown code. Works before
  /// signing in, without either verdict.
  Future<FriendChallenge?> challenge(String code);

  /// Records an answer to a challenge once this juror has decided the case,
  /// and returns it with both verdicts.
  Future<FriendChallenge> answerChallenge(String code);
  Future<CaseSplit> caseSplit(String caseKey);
  Future<MiniCase> todayMini();
  Future<List<League>> leagues();
  Future<String> createLeague(String name);
  Future<void> joinLeague(String code);
  Future<void> leaveLeague(String id);
  Future<void> deleteAccount();
  void dispose();
}
