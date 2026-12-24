import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';
import '../conversation/room_talk.dart';
import '../models/models.dart';
import '../models/play.dart';
import 'demo_cases.dart';
import 'mini_cases.dart';
import '../models/progress.dart';
import 'jury_repository.dart';

class DemoRepository implements JuryRepository {
  DemoRepository({
    this.preferences,
    this.latency = const Duration(milliseconds: 350),
    Random? random,
    List<CaseFile>? cases,
  }) : _random = random ?? Random.secure(),
       cases = cases ?? demoCases;
  final SharedPreferences? preferences;

  /// The case library. The three original cases unless a test supplies more.
  final List<CaseFile> cases;
  final Duration latency;

  /// Draws room codes. Tests pass a seeded one so screens repeat exactly.
  final Random _random;
  PlayerData? _player;
  final _events = StreamController<void>.broadcast();
  static const storageKey = 'sixth_seat_demo_v1';
  @override
  bool get isDemo => true;
  @override
  Stream<void> get passwordRecoveryEvents => const Stream<void>.empty();
  @override
  Stream<void> get signedInEvents => const Stream<void>.empty();
  @override
  Future<void> resendConfirmation(String email) async {}
  @override
  Future<void> verifySignupCode(String email, String code) async {}
  @override
  Future<void> verifyRecoveryCode(String email, String code) async {}
  @override
  Future<void> updatePassword(String password) async =>
      throw const JuryException('Demo profiles do not have passwords.');
  @override
  String? get currentUserId => _player?.id;
  Future<void> _pause() => Future<void>.delayed(latency);
  @override
  Future<PlayerData> signIn({
    String? email,
    String? password,
    String? name,
    bool create = false,
  }) async {
    await _pause();
    final raw = preferences?.getString(storageKey);
    try {
      if (raw != null) _player = PlayerData.fromJson(jsonDecode(raw));
    } catch (_) {
      /* Recover an obsolete/corrupted local snapshot. */
    }
    _player ??= PlayerData(
      id: 'demo-you',
      name: 'Alex Morgan',
      notices: [
        JuryNotice(
          id: 'welcome',
          title: 'Your seat is waiting',
          body:
              'Welcome to the room. Start with The Glass Hour and make your first considered call.',
        ),
      ],
    );
    return _player!;
  }

  @override
  Future<void> resetPassword(String email) async => throw const JuryException(
    'Account recovery is available after Supabase is configured. You can continue with a demo profile.',
  );
  @override
  Future<PlayerData> loadPlayer() async => _player!;
  @override
  Future<void> savePlayer(PlayerData player) async {
    _player = player;
    await preferences?.setString(storageKey, jsonEncode(player.toJson()));
  }

  @override
  Future<List<CaseFile>> loadCases() async => cases;
  @override
  Future<JuryRound> openRoom(
    String caseId, {
    bool private = false,
    String? code,
  }) async {
    await _pause();
    if (code != null && code != 'JURY06') {
      throw const JuryException(
        'That demo room was not found. Try JURY06, or create a new room.',
      );
    }
    if (_player!.round != null &&
        _player!.round!.stage != RoundStage.complete) {
      throw const JuryException(
        'You already have a seat. Resume your room or leave it first.',
      );
    }
    final r = JuryRound(
      id: 'demo-${DateTime.now().microsecondsSinceEpoch}',
      code: code ?? _code(),
      caseId: code == null ? caseId : cases.first.id,
      hostId: _player!.id,
      isPrivate: private || code != null,
      jurors: [Juror(_player!.id, _player!.name)],
    );
    _player!.round = r;
    await savePlayer(_player!);
    return r;
  }

  String _code() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    return List.generate(6, (_) => chars[_random.nextInt(chars.length)]).join();
  }

  JuryRound _room(String id) {
    final r = _player?.round;
    if (r == null || r.id != id) {
      throw const JuryException('This room has ended. Return to the lobby.');
    }
    return r;
  }

  @override
  Future<JuryRound> refreshRoom(String id) async => _room(id);
  Future<void> addSimulatedJuror(String id) async {
    final r = _room(id);
    if (r.stage != RoundStage.waiting || r.jurors.length >= 6) return;
    final i = r.jurors.length - 1;
    r.jurors.add(Juror('sim-$i', personas[i].name, isDemo: true));
    await _save();
  }

  Future<void> _save() async {
    await savePlayer(_player!);
    if (!_events.isClosed) _events.add(null);
  }

  @override
  Future<void> leaveRoom(String id) async {
    _room(id);
    _player!.round = null;
    await _save();
  }

  @override
  Future<void> startRoom(String id) async {
    final r = _room(id);
    if (r.jurors.length < 4) {
      throw const JuryException('A jury needs at least four jurors.');
    }
    if (r.stage != RoundStage.waiting) return;
    r.stage = RoundStage.briefing;
    await _save();
  }

  @override
  Future<void> review(String roomId, String exhibitId) async {
    final r = _room(roomId);
    final c = cases.firstWhere((c) => c.id == r.caseId);
    if (r.stage == RoundStage.waiting ||
        r.stage == RoundStage.complete ||
        r.stage == RoundStage.cancelled) {
      throw const JuryException('Evidence review is not open for this room.');
    }
    if (!c.evidence.any((e) => e.id == exhibitId)) {
      throw const JuryException('Exhibit not found.');
    }
    r.reviewed.add(exhibitId);
    await _save();
  }

  @override
  Future<void> vote(
    String roomId,
    Decision decision, {
    bool finalVote = false,
    String reason = '',
  }) async {
    await _pause();
    final r = _room(roomId);
    final c = cases.firstWhere((c) => c.id == r.caseId);
    if (r.reviewed.length < c.evidence.length) {
      throw const JuryException(
        'Review every exhibit before casting your vote.',
      );
    }
    if (!finalVote) {
      if (r.stage != RoundStage.briefing && r.stage != RoundStage.initialVote) {
        throw const JuryException('Your initial ballot is already sealed.');
      }
      r.initial = decision;
      r.stage = RoundStage.deliberation;
      // The jurors' own opening exchange follows, posted one by one as they
      // type it (see JuryController).
      r.messages = [
        RoomMessage(
          id: 'intro',
          senderId: 'system',
          name: 'The room',
          body:
              'Your first impressions are sealed. Discuss the evidence, not the person.',
          system: true,
        ),
      ];
    } else {
      if (r.stage != RoundStage.finalVote) {
        throw const JuryException('Final voting is not open.');
      }
      if (reason.trim().length < 20 || reason.trim().length > 2000) {
        throw const JuryException(
          'Explain your decision in 20–2,000 characters.',
        );
      }
      r.finalDecision = decision;
      r.reason = reason.trim();
      // The simulated jurors vote where the discussion left them.
      final talk = RoomTalk(c, r);
      final sims = talk.votes().values;
      r.finalCount = sims.length + 1;
      r.responsibleCount =
          sims.where((d) => d == Decision.responsible).length +
          (decision == Decision.responsible ? 1 : 0);
      r.stage = RoundStage.complete;
      if (!_player!.history.any((h) => h.roomId == r.id)) {
        final citations = r.messages
            .where((m) => m.senderId == _player!.id && m.exhibitId != null)
            .length;
        // The same rule as the server: jurors who came round to this
        // verdict after the player's arguments moved them, and the agree or
        // good-point reactions on the player's messages.
        final votes = talk.votes();
        final swayed = talk.won.where((id) => votes[id] == decision).length;
        final nods = r.messages
            .where((m) => m.senderId == _player!.id)
            .fold<int>(
              0,
              (n, m) =>
                  n +
                  (m.reactions[Reaction.agree] ?? 0) +
                  (m.reactions[Reaction.point] ?? 0),
            );
        final points =
            60 +
            r.reviewed.length * 10 +
            (citations > 0 ? 20 : 0) +
            swayed.clamp(0, 3) * 15 +
            nods.clamp(0, 5) * 2;
        _player!.history.insert(
          0,
          CaseRecord(
            roomId: r.id,
            caseId: c.id,
            title: c.title,
            outcome: r.responsibleCount! * 2 == r.finalCount
                ? 'Hung jury'
                : c.label(
                    r.responsibleCount! * 2 > r.finalCount
                        ? Decision.responsible
                        : Decision.notResponsible,
                  ),
            reason: r.reason,
            points: points,
            reviewed: r.reviewed.length,
            citations: citations,
            date: DateTime.now(),
            changedMind: r.initial != r.finalDecision,
            vote: decision,
            mode: 'room',
            swayed: swayed,
            nods: nods,
          ),
        );
        if (_player!.notifications) {
          _player!.notices.insert(
            0,
            JuryNotice(
              id: r.id,
              title: 'Case closed · ${c.title}',
              body:
                  '${swayed == 1
                      ? 'You brought a juror round to your view. '
                      : swayed > 1
                      ? 'You brought $swayed jurors round to your view. '
                      : ''}Your analysis is ready. You earned $points points for participating thoughtfully.',
            ),
          );
        }
      }
    }
    await _save();
  }

  @override
  Future<void> beginFinalVote(String roomId) async {
    final r = _room(roomId);
    if (r.stage != RoundStage.deliberation) {
      throw const JuryException('Deliberation has not started.');
    }
    r.stage = RoundStage.finalVote;
    await _save();
  }

  @override
  Future<void> sendMessage(
    String roomId,
    String body,
    String? exhibitId, {
    String? replyTo,
  }) async {
    final r = _room(roomId);
    if (r.stage != RoundStage.deliberation) {
      throw const JuryException('Discussion is closed for this round.');
    }
    if (body.trim().isEmpty || body.length > 2000) {
      throw const JuryException('Write a message of up to 2,000 characters.');
    }
    if (exhibitId != null &&
        !cases
            .firstWhere((c) => c.id == r.caseId)
            .evidence
            .any((e) => e.id == exhibitId)) {
      throw const JuryException('Choose an exhibit from this case.');
    }
    r.messages.add(
      RoomMessage(
        id: 'msg-${DateTime.now().microsecondsSinceEpoch}',
        senderId: _player!.id,
        name: _player!.name,
        body: body.trim(),
        exhibitId: exhibitId,
        replyTo: r.messages.any((m) => m.id == replyTo) ? replyTo : null,
      ),
    );
    await _save();
  }

  /// Posts what a simulated juror says, with the reaction they leave on the
  /// message they answer.
  Future<void> postSimMessage(String roomId, Beat beat) async {
    final r = _room(roomId);
    if (r.stage != RoundStage.deliberation ||
        r.messages.any((m) => m.id == beat.id)) {
      return;
    }
    final juror = r.jurors.where((j) => j.id == beat.jurorId).firstOrNull;
    if (juror == null) return;
    r.messages.add(
      RoomMessage(
        id: beat.id,
        senderId: juror.id,
        name: juror.name,
        body: beat.text,
        exhibitId: beat.cites,
        replyTo: beat.replyTo,
        note: beat.note,
      ),
    );
    final target = r.messages.where((m) => m.id == beat.replyTo).firstOrNull;
    if (beat.reaction != null && target != null) {
      target.reactions[beat.reaction!] =
          (target.reactions[beat.reaction!] ?? 0) + 1;
    }
    await _save();
  }

  @override
  Future<void> react(
    String roomId,
    String messageId,
    Reaction? reaction,
  ) async {
    final r = _room(roomId);
    final m = r.messages.where((m) => m.id == messageId).firstOrNull;
    if (m == null || m.system) return;
    final old = m.mine;
    if (old != null) {
      final left = (m.reactions[old] ?? 1) - 1;
      left > 0 ? m.reactions[old] = left : m.reactions.remove(old);
    }
    m.mine = reaction == old ? null : reaction;
    if (m.mine != null) m.reactions[m.mine!] = (m.reactions[m.mine!] ?? 0) + 1;
    await _save();
  }

  @override
  Stream<String> typingIn(String roomId) => const Stream<String>.empty();
  @override
  Future<void> announceTyping(String roomId) async {}

  @override
  Future<void> reportMessage(String roomId, String messageId) async {
    _room(roomId);
    await _pause();
  }

  @override
  Future<List<RankingEntry>> rankings() async => [
    const RankingEntry('Maya Reed', 1840, 16),
    const RankingEntry('Noor Patel', 1620, 14),
    const RankingEntry('Theo Brooks', 1480, 13),
    RankingEntry(_player!.name, _player!.points, _player!.history.length),
  ]..sort((a, b) => b.points.compareTo(a.points));
  @override
  Stream<void> watchRoom(String id) => _events.stream;

  /// A stable crowd for each case, so the split looks the same every time
  /// it is opened on this device.
  CaseSplit _crowd(String caseKey) {
    final seed = caseKey.codeUnits.fold(7, (a, b) => (a * 31 + b) & 0x7fffffff);
    final total = 40 + seed % 90;
    final yes = (total * (25 + seed % 50) / 100).round();
    return CaseSplit(responsible: yes, notResponsible: total - yes);
  }

  final _leagues = <League>[];

  @override
  Future<SoloResult> submitSolo(
    String caseKey,
    Decision decision, {
    String reason = '',
    int reviewed = 0,
    int? guess,
    Map<String, dynamic>? game,
  }) async {
    await _pause();
    final p = _player!;
    final crowd = _crowd(caseKey);
    final split = CaseSplit(
      responsible:
          crowd.responsible + (decision == Decision.responsible ? 1 : 0),
      notResponsible:
          crowd.notResponsible + (decision == Decision.notResponsible ? 1 : 0),
    );
    final existing = p.history.where((r) => r.caseId == caseKey && !r.isRoom);
    if (existing.isNotEmpty) {
      return SoloResult(
        split: crowd,
        points: 0,
        vote: existing.first.vote ?? decision,
        alreadyGiven: true,
      );
    }
    final mini = caseKey.startsWith('mini:');
    if (!mini && reason.trim().length < 20) {
      throw const JuryException('Explain your verdict in 20–2,000 characters.');
    }
    final file = mini ? null : cases.where((c) => c.id == caseKey).firstOrNull;
    // The weekly case earns its bonus for seven days after release.
    final release = DateTime.tryParse(file?.dailyReleaseDate ?? '');
    final age = release == null
        ? null
        : indiaToday()
              .difference(
                DateTime.utc(release.year, release.month, release.day),
              )
              .inDays;
    final daily = age != null && age >= 0 && age < 7;
    final mode = mini ? 'mini' : (daily ? 'daily' : 'solo');
    final reading = guess == null
        ? null
        : GuessResult.score(guess, split, decision);
    final points =
        (mini ? 15 : 20 + reviewed.clamp(0, 4) * 5 + (daily ? 15 : 0)) +
        (reading?.bonus ?? 0);
    p.history.insert(
      0,
      CaseRecord(
        roomId: 'solo:$caseKey',
        caseId: caseKey,
        title: mini ? miniForDay(indiaToday()).title : (file?.title ?? caseKey),
        outcome: mini
            ? 'Daily mini'
            : (daily ? 'Weekly verdict' : 'Solo verdict'),
        reason: reason.trim(),
        points: points,
        reviewed: mini ? 0 : reviewed.clamp(0, 4),
        citations: 0,
        date: DateTime.now(),
        // A Holdout records the call the player defended; ending on the other
        // verdict counts as a change of mind.
        changedMind:
            game?['first'] is String && game!['first'] != decision.name,
        vote: decision,
        minority: split.isMinority(decision),
        mode: mode,
        guess: reading,
        game: game,
      ),
    );
    await savePlayer(p);
    return SoloResult(
      split: split,
      points: points,
      vote: decision,
      guess: reading,
    );
  }

  @override
  Future<SoloResult> revisitSolo(
    String caseKey,
    Decision decision, {
    required String reason,
    int reviewed = 0,
    Map<String, dynamic>? game,
  }) async {
    await _pause();
    final p = _player!;
    final i = p.history.indexWhere((r) => r.caseId == caseKey && !r.isRoom);
    if (i < 0) throw const JuryException('Give your verdict first.');
    final old = p.history[i];
    final file = cases.where((c) => c.id == caseKey).firstOrNull;
    if (old.revisit != null) {
      throw const JuryException('You have already revisited this verdict.');
    }
    if (!canRevisit(old, file)) {
      throw const JuryException('There is no new evidence to revisit yet.');
    }
    if (reason.trim().length < 20) {
      throw const JuryException('Explain your verdict in 20–2,000 characters.');
    }
    final crowd = _crowd(caseKey);
    final split = CaseSplit(
      responsible:
          crowd.responsible + (decision == Decision.responsible ? 1 : 0),
      notResponsible:
          crowd.notResponsible + (decision == Decision.notResponsible ? 1 : 0),
    );
    p.history[i] = CaseRecord(
      roomId: old.roomId,
      caseId: old.caseId,
      title: old.title,
      outcome: old.outcome,
      reason: reason.trim(),
      points: old.points + 10,
      reviewed: reviewed.clamp(old.reviewed, file!.evidence.length),
      citations: 0,
      date: old.date,
      changedMind: old.changedMind || old.vote != decision,
      vote: decision,
      minority: split.isMinority(decision),
      mode: old.mode,
      guess: old.guess,
      game: game ?? old.game,
      revisit: Revisit(first: old.vote ?? decision, date: DateTime.now()),
    );
    await savePlayer(p);
    return SoloResult(
      split: split,
      points: 10,
      vote: decision,
      revisited: true,
    );
  }

  static const _accountOnly = JuryException(
    'Challenges go to friends with accounts. Create a free account to send one.',
  );
  @override
  Future<String> createChallenge(String caseKey) async => throw _accountOnly;
  @override
  Future<FriendChallenge?> challenge(String code) async => null;
  @override
  Future<FriendChallenge> answerChallenge(String code) async =>
      throw _accountOnly;

  @override
  Future<CaseSplit> caseSplit(String caseKey) async => _crowd(caseKey);
  @override
  Future<MiniCase> todayMini() async => miniForDay(indiaToday());

  @override
  Future<List<League>> leagues() async => List.of(_leagues);
  @override
  Future<String> createLeague(String name) async {
    if (name.trim().length < 2) {
      throw const JuryException('Name your league in 2–40 characters.');
    }
    final code = 'LG${(_leagues.length + 1).toString().padLeft(4, '0')}';
    _leagues.add(
      League(
        id: code,
        name: name.trim(),
        code: code,
        standings: [
          LeagueStanding(_player!.name, 0, _player!.points, true),
          const LeagueStanding('Maya Reed', 85, 420, false),
          const LeagueStanding('Theo Brooks', 40, 260, false),
        ],
      ),
    );
    return code;
  }

  @override
  Future<void> joinLeague(String code) async => throw const JuryException(
    'Leagues with friends need an account. Demo leagues stay on this device.',
  );
  @override
  Future<void> leaveLeague(String id) async =>
      _leagues.removeWhere((l) => l.id == id);

  @override
  Future<void> signOut() async {
    await savePlayer(_player!);
    _player = null;
  }

  @override
  Future<void> deleteAccount() async {
    await preferences?.remove(storageKey);
    _player = null;
  }

  @override
  void dispose() {
    _events.close();
  }
}
