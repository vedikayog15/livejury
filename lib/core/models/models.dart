import 'play.dart';

enum RoundStage {
  waiting,
  briefing,
  initialVote,
  deliberation,
  finalVote,
  complete,
  cancelled,
}

enum Decision { responsible, notResponsible }

enum EvidenceKind { document, witness, diagram, audio }

class Exhibit {
  const Exhibit({
    required this.id,
    required this.title,
    required this.kind,
    required this.source,
    required this.summary,
    required this.content,
    required this.caution,
  });
  final String id, title, source, summary, content, caution;
  final EvidenceKind kind;
  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'kind': kind.name,
    'source': source,
    'summary': summary,
    'content': content,
    'caution': caution,
  };
  factory Exhibit.fromJson(Map<String, dynamic> j) => Exhibit(
    id: j['id'],
    title: j['title'],
    kind: EvidenceKind.values.byName(j['kind']),
    source: j['source'],
    summary: j['summary'],
    content: j['content'],
    caution: j['caution'],
  );
}

class CaseFile {
  const CaseFile({
    required this.id,
    required this.number,
    required this.title,
    required this.subtitle,
    required this.category,
    required this.minutes,
    required this.difficulty,
    required this.summary,
    required this.question,
    required this.parties,
    required this.timeline,
    required this.evidence,
    required this.debrief,
    this.dailyReleaseDate,
    this.artUrl,
    this.artAlt,
    this.photo,
    this.script,
    this.holdout,
    this.drops = const {},
  });
  final String id,
      number,
      title,
      subtitle,
      category,
      difficulty,
      summary,
      question,
      parties,
      debrief;
  final int minutes;
  final String? dailyReleaseDate;

  /// An illustration made by the retired art job. Kept so old payloads load,
  /// but no longer shown: cases use a bundled photograph or the drawn scene.
  final String? artUrl, artAlt;

  /// The key of a photograph bundled with the app (see case_photos.dart).
  final String? photo;

  /// How simulated jurors discuss this case, and its solo Holdout. Older and
  /// admin-written cases have neither; the room then improvises from the
  /// exhibits and solo play keeps the classic form.
  final RoomScript? script;
  final Holdout? holdout;

  /// Late evidence: days after release when a held-back exhibit arrives, by
  /// exhibit id. Only weekly cases have any; live rooms always see every
  /// exhibit, and only solo play waits for them.
  final Map<String, int> drops;

  /// The day the case was released, in India, for a weekly case.
  DateTime? get releaseDay {
    final d = DateTime.tryParse(dailyReleaseDate ?? '');
    return d == null ? null : DateTime.utc(d.year, d.month, d.day);
  }

  /// When [e] arrives in the solo case file, or null when it was there from
  /// the start.
  DateTime? arrivesOn(Exhibit e) {
    final release = releaseDay, day = drops[e.id];
    return release == null || day == null
        ? null
        : release.add(Duration(days: day));
  }

  /// Whether [e] is in the solo case file on [today] (an India day).
  bool isOpen(Exhibit e, DateTime today) {
    final at = arrivesOn(e);
    return at == null || !today.isBefore(at);
  }

  /// The exhibits a solo player can read on [today].
  List<Exhibit> openEvidence(DateTime today) => [
    for (final e in evidence)
      if (isOpen(e, today)) e,
  ];

  /// The day the last held-back exhibit arrives, or null if none is held.
  DateTime? get completeOn {
    DateTime? last;
    for (final e in evidence) {
      final at = arrivesOn(e);
      if (at != null && (last == null || at.isAfter(last))) last = at;
    }
    return last;
  }

  /// Whether every exhibit is in the solo case file on [today].
  bool isComplete(DateTime today) =>
      completeOn == null || !today.isBefore(completeOn!);
  final List<Map<String, String>> timeline;
  final List<Exhibit> evidence;
  bool get isCivil => category == 'Civil';
  String label(Decision d) => isCivil
      ? (d == Decision.responsible ? 'Liable' : 'Not liable')
      : (d == Decision.responsible ? 'Guilty' : 'Not guilty');
  String get standard => isCivil
      ? 'In this fictional game, decide whether responsibility is more likely than not.'
      : 'In this fictional game, a guilty vote requires the evidence to leave no reasonable doubt.';
  Map<String, dynamic> toJson() => {
    'id': id,
    'number': number,
    'title': title,
    'subtitle': subtitle,
    'category': category,
    'minutes': minutes,
    'difficulty': difficulty,
    'summary': summary,
    'question': question,
    'parties': parties,
    'timeline': timeline,
    'evidence': evidence.map((e) => e.toJson()).toList(),
    'debrief': debrief,
    if (dailyReleaseDate != null) 'daily_release_date': dailyReleaseDate,
    if (artUrl != null) 'art_url': artUrl,
    if (artAlt != null) 'art_alt': artAlt,
    if (photo != null) 'photo': photo,
    if (script != null) 'script': script!.toJson(),
    if (holdout != null) 'holdout': holdout!.toJson(),
    if (drops.isNotEmpty) 'drops': drops,
  };
  factory CaseFile.fromJson(Map<String, dynamic> j) => CaseFile(
    id: j['id'],
    number: j['number'],
    title: j['title'],
    subtitle: j['subtitle'],
    category: j['category'],
    minutes: j['minutes'],
    difficulty: j['difficulty'],
    summary: j['summary'],
    question: j['question'],
    parties: j['parties'],
    timeline: (j['timeline'] as List)
        .map((e) => Map<String, String>.from(e))
        .toList(),
    evidence: (j['evidence'] as List)
        .map((e) => Exhibit.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
    debrief: j['debrief'],
    dailyReleaseDate: j['daily_release_date'],
    // Only an https image is shown; anything else falls back to the drawing.
    artUrl:
        (j['art_url'] is String &&
            (j['art_url'] as String).startsWith('https://'))
        ? j['art_url']
        : null,
    artAlt: j['art_alt'],
    photo: j['photo'] is String ? j['photo'] : null,
    script: j['script'] is Map
        ? RoomScript.fromJson(Map<String, dynamic>.from(j['script']))
        : null,
    holdout: j['holdout'] is Map
        ? Holdout.fromJson(Map<String, dynamic>.from(j['holdout']))
        : null,
    drops: {
      if (j['drops'] is Map)
        for (final e in (j['drops'] as Map).entries)
          if (e.value is num) '${e.key}': (e.value as num).toInt(),
    },
  );
}

class Juror {
  const Juror(this.id, this.name, {this.isDemo = false});
  final String id, name;
  final bool isDemo;
  String get initials => name
      .split(' ')
      .where((p) => p.isNotEmpty)
      .take(2)
      .map((p) => p[0])
      .join()
      .toUpperCase();
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'is_demo': isDemo};
  factory Juror.fromJson(Map<String, dynamic> j) =>
      Juror(j['id'], j['name'], isDemo: j['is_demo'] ?? false);
}

/// The reactions a juror can leave on a message.
enum Reaction { agree, point, evidence }

String reactionLabel(Reaction r) => switch (r) {
  Reaction.agree => 'Agree',
  Reaction.point => 'Good point',
  Reaction.evidence => 'Needs evidence',
};

class RoomMessage {
  RoomMessage({
    required this.id,
    required this.senderId,
    required this.name,
    required this.body,
    this.exhibitId,
    this.system = false,
    this.replyTo,
    this.note,
    Map<Reaction, int>? reactions,
    this.mine,
  }) : reactions = reactions ?? {};
  final String id, senderId, name, body;
  final String? exhibitId;
  final bool system;

  /// The message this one answers, shown as a quote above it.
  final String? replyTo;

  /// A small label above the message, such as “Changed their mind”.
  final String? note;

  /// Counts by reaction, and this juror's own reaction if any.
  final Map<Reaction, int> reactions;
  Reaction? mine;
  Map<String, dynamic> toJson() => {
    'id': id,
    'sender_id': senderId,
    'name': name,
    'body': body,
    'exhibit_id': exhibitId,
    'system': system,
    if (replyTo != null) 'reply_to': replyTo,
    if (note != null) 'note': note,
    if (reactions.isNotEmpty)
      'reactions': {for (final e in reactions.entries) e.key.name: e.value},
    if (mine != null) 'my_reaction': mine!.name,
  };
  factory RoomMessage.fromJson(Map<String, dynamic> j) => RoomMessage(
    id: j['id'],
    senderId: j['sender_id'],
    name: j['name'],
    body: j['body'],
    exhibitId: j['exhibit_id'],
    system: j['system'] ?? false,
    replyTo: j['reply_to'],
    note: j['note'],
    reactions: {
      for (final e in Map<String, dynamic>.from(
        j['reactions'] as Map? ?? {},
      ).entries)
        if (Reaction.values.any((r) => r.name == e.key) && (e.value as num) > 0)
          Reaction.values.byName(e.key): (e.value as num).toInt(),
    },
    mine: Reaction.values.where((r) => r.name == j['my_reaction']).firstOrNull,
  );
}

class JuryRound {
  JuryRound({
    required this.id,
    required this.code,
    required this.caseId,
    required this.hostId,
    required this.isPrivate,
    this.stage = RoundStage.waiting,
    List<Juror>? jurors,
    Set<String>? reviewed,
    List<RoomMessage>? messages,
    this.initial,
    this.finalDecision,
    this.reason = '',
    this.responsibleCount,
    this.finalCount = 0,
    Map<String, dynamic>? sim,
  }) : jurors = jurors ?? [],
       reviewed = reviewed ?? {},
       messages = messages ?? [],
       sim = sim ?? {};
  final String id, code, caseId, hostId;
  final bool isPrivate;
  RoundStage stage;
  List<Juror> jurors;
  Set<String> reviewed;
  List<RoomMessage> messages;
  Decision? initial, finalDecision;
  String reason;
  int? responsibleCount;
  int finalCount;

  /// Where a demo room's simulated jurors stand and what they have said.
  /// Owned by the room's conversation; empty in a real room.
  Map<String, dynamic> sim;
  // Constructor field defaults stay independently allocated for each round.
  JuryRound._({
    required this.id,
    required this.code,
    required this.caseId,
    required this.hostId,
    required this.isPrivate,
    required this.stage,
    required this.jurors,
    required this.reviewed,
    required this.messages,
    this.initial,
    this.finalDecision,
    required this.reason,
    this.responsibleCount,
    required this.finalCount,
    required this.sim,
  });
  Map<String, dynamic> toJson() => {
    'id': id,
    'code': code,
    'case_id': caseId,
    'host_id': hostId,
    'is_private': isPrivate,
    'stage': stage.name,
    'jurors': jurors.map((e) => e.toJson()).toList(),
    'reviewed': reviewed.toList(),
    'messages': messages.map((e) => e.toJson()).toList(),
    'initial': initial?.name,
    'final_decision': finalDecision?.name,
    'reason': reason,
    'responsible_count': responsibleCount,
    'final_count': finalCount,
    if (sim.isNotEmpty) 'sim': sim,
  };
  factory JuryRound.fromJson(Map<String, dynamic> j) => JuryRound._(
    id: j['id'],
    code: j['code'],
    caseId: j['case_id'],
    hostId: j['host_id'] ?? '',
    isPrivate: j['is_private'],
    stage: RoundStage.values.byName(j['stage']),
    jurors: (j['jurors'] as List? ?? [])
        .map((e) => Juror.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
    reviewed: Set<String>.from(j['reviewed'] ?? []),
    messages: (j['messages'] as List? ?? [])
        .map((e) => RoomMessage.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
    initial: j['initial'] == null ? null : Decision.values.byName(j['initial']),
    finalDecision: j['final_decision'] == null
        ? null
        : Decision.values.byName(j['final_decision']),
    reason: j['reason'] ?? '',
    responsibleCount: j['responsible_count'],
    finalCount: j['final_count'] ?? 0,
    sim: Map<String, dynamic>.from(j['sim'] as Map? ?? {}),
  );
}

class CaseRecord {
  const CaseRecord({
    required this.roomId,
    required this.caseId,
    required this.title,
    required this.outcome,
    required this.reason,
    required this.points,
    required this.reviewed,
    required this.citations,
    required this.date,
    required this.changedMind,
    this.vote,
    this.minority = false,
    this.mode = 'room',
    this.guess,
    this.game,
    this.swayed = 0,
    this.nods = 0,
    this.revisit,
  });
  final String roomId, caseId, title, outcome, reason;
  final int points, reviewed, citations;
  final DateTime date;
  final bool changedMind;

  /// This juror's final verdict, when known. Older records predate it.
  final Decision? vote;

  /// True when this juror's verdict differed from most jurors on the case.
  final bool minority;

  /// `room`, `solo`, `daily` or `mini`.
  final String mode;

  /// The player's guess at how many would agree with them, when they made one.
  final GuessResult? guess;

  /// How a solo Holdout went (see HoldoutScore), when the case had one.
  final Map<String, dynamic>? game;

  /// In a live room: jurors who came round to this juror's verdict after
  /// engaging with their arguments, and the agree or good-point reactions
  /// their messages received. Counts only, never names.
  final int swayed, nods;

  /// A second look at a weekly verdict once its late evidence arrived.
  final Revisit? revisit;
  bool get isRoom => mode == 'room';
  Map<String, dynamic> toJson() => {
    'room_id': roomId,
    'case_id': caseId,
    'title': title,
    'outcome': outcome,
    'reason': reason,
    'points': points,
    'reviewed': reviewed,
    'citations': citations,
    'date': date.toIso8601String(),
    'changed_mind': changedMind,
    if (vote != null) 'vote': vote!.name,
    'minority': minority,
    'mode': mode,
    if (guess != null) 'guess': guess!.toJson(),
    if (game != null) 'game': game,
    if (swayed > 0) 'swayed': swayed,
    if (nods > 0) 'nods': nods,
    if (revisit != null) 'revisit': revisit!.toJson(),
  };
  factory CaseRecord.fromJson(Map<String, dynamic> j) => CaseRecord(
    roomId: j['room_id'],
    caseId: j['case_id'],
    title: j['title'],
    outcome: j['outcome'],
    reason: j['reason'],
    points: j['points'],
    reviewed: j['reviewed'],
    citations: j['citations'],
    date: DateTime.parse(j['date']),
    changedMind: j['changed_mind'] ?? false,
    vote: switch (j['vote']) {
      'responsible' => Decision.responsible,
      'notResponsible' => Decision.notResponsible,
      _ => null,
    },
    minority: j['minority'] ?? false,
    mode: j['mode'] ?? 'room',
    guess: j['guess'] is Map
        ? GuessResult.fromJson(Map<String, dynamic>.from(j['guess']))
        : null,
    game: j['game'] is Map ? Map<String, dynamic>.from(j['game']) : null,
    swayed: (j['swayed'] as num?)?.toInt() ?? 0,
    nods: (j['nods'] as num?)?.toInt() ?? 0,
    revisit: j['revisit'] is Map
        ? Revisit.fromJson(Map<String, dynamic>.from(j['revisit']))
        : null,
  );
}

/// A weekly verdict looked at again after the late evidence arrived.
class Revisit {
  const Revisit({required this.first, required this.date});

  /// The verdict before the second look.
  final Decision first;
  final DateTime date;
  Map<String, dynamic> toJson() => {
    'first': first.name,
    'date': date.toIso8601String(),
  };
  factory Revisit.fromJson(Map<String, dynamic> j) => Revisit(
    first: j['first'] == Decision.responsible.name
        ? Decision.responsible
        : Decision.notResponsible,
    date: DateTime.tryParse('${j['date']}') ?? DateTime.now(),
  );
}

/// A friend's challenge: their verdict on a case, sealed until you give yours.
class FriendChallenge {
  const FriendChallenge({
    required this.code,
    required this.caseId,
    required this.title,
    required this.category,
    required this.from,
    this.isMine = false,
    this.open = true,
    this.theirVote,
    this.myVote,
    this.answers,
  });
  final String code, caseId, title, category, from;

  /// The player opened their own link.
  final bool isMine;

  /// A mini can only be answered on its own day.
  final bool open;

  /// The sender's verdict, shown only once the player has given theirs.
  final Decision? theirVote;
  final Decision? myVote;

  /// How many friends answered; only the sender sees it.
  final int? answers;
  bool get isMini => caseId.startsWith('mini:');
  static Decision? _vote(Object? v) => switch (v) {
    'responsible' => Decision.responsible,
    'notResponsible' => Decision.notResponsible,
    _ => null,
  };
  factory FriendChallenge.fromJson(Map<String, dynamic> j) => FriendChallenge(
    code: j['code'],
    caseId: j['case_id'],
    title: j['title'] ?? 'A case',
    category: j['category'] ?? 'Criminal',
    from: j['from'] ?? 'A friend',
    isMine: j['is_mine'] == true,
    open: j['open'] != false,
    theirVote: _vote(j['their_vote']),
    myVote: _vote(j['my_vote']),
    answers: (j['answers'] as num?)?.toInt(),
  );
}

/// The link that opens a challenge in the web app.
String challengeLink(String code) =>
    'https://live-jury.web.app/?challenge=$code';

/// A guess at what share of all jurors reached the same verdict as you,
/// scored once the split is known. Too few votes and it does not count yet.
class GuessResult {
  const GuessResult({
    required this.guess,
    required this.actual,
    required this.bonus,
    required this.scored,
  });
  final int guess, actual, bonus;
  final bool scored;
  int get off => (guess - actual).abs();

  /// Votes needed, including yours, before a guess earns points.
  static const minVotes = 5;

  /// The same rule as the server: within 5 points earns 10, within 15 earns 5.
  factory GuessResult.score(int guess, CaseSplit split, Decision vote) {
    final g = guess.clamp(0, 100);
    final actual = split.percentFor(vote);
    final scored = split.total >= minVotes;
    final off = (g - actual).abs();
    return GuessResult(
      guess: g,
      actual: actual,
      scored: scored,
      bonus: !scored
          ? 0
          : off <= 5
          ? 10
          : off <= 15
          ? 5
          : 0,
    );
  }
  Map<String, dynamic> toJson() => {
    'guess': guess,
    'actual': actual,
    'bonus': bonus,
    'scored': scored,
  };
  factory GuessResult.fromJson(Map<String, dynamic> j) => GuessResult(
    guess: (j['guess'] as num?)?.toInt() ?? 0,
    actual: (j['actual'] as num?)?.toInt() ?? 0,
    bonus: (j['bonus'] as num?)?.toInt() ?? 0,
    scored: j['scored'] == true,
  );
}

/// A sixty-second case: a scenario, two clues and one question.
class MiniCase {
  const MiniCase({
    required this.id,
    required this.title,
    required this.category,
    required this.scenario,
    required this.clues,
    required this.question,
  });
  final String id, title, category, scenario, question;
  final List<String> clues;
  String get key => 'mini:$id';
  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'category': category,
    'scenario': scenario,
    'clues': clues,
    'question': question,
  };
  factory MiniCase.fromJson(Map<String, dynamic> j) => MiniCase(
    id: j['id'],
    title: j['title'],
    category: j['category'],
    scenario: j['scenario'],
    clues: List<String>.from(j['clues']),
    question: j['question'],
  );
}

/// How every juror who finished a case voted: solo verdicts plus final room
/// ballots. Aggregates only; individual ballots stay private.
class CaseSplit {
  const CaseSplit({required this.responsible, required this.notResponsible});
  final int responsible, notResponsible;
  int get total => responsible + notResponsible;
  double get responsibleShare => total == 0 ? 0 : responsible / total;
  int countFor(Decision d) =>
      d == Decision.responsible ? responsible : notResponsible;
  int percentFor(Decision d) =>
      total == 0 ? 0 : (countFor(d) * 100 / total).round();

  /// A verdict is in the minority when strictly fewer jurors chose it.
  bool isMinority(Decision d) => countFor(d) * 2 < total;
  factory CaseSplit.fromJson(Map<String, dynamic> j) => CaseSplit(
    responsible: (j['responsible'] as num?)?.toInt() ?? 0,
    notResponsible: (j['not_responsible'] as num?)?.toInt() ?? 0,
  );
}

/// The result of a solo verdict: the split including this juror, and points.
class SoloResult {
  const SoloResult({
    required this.split,
    required this.points,
    required this.vote,
    this.alreadyGiven = false,
    this.guess,
    this.revisited = false,
  });
  final CaseSplit split;
  final int points;
  final Decision vote;
  final bool alreadyGiven;
  final GuessResult? guess;

  /// A second look after late evidence, rather than a first verdict.
  final bool revisited;
  bool get minority => split.isMinority(vote);
}

class LeagueStanding {
  const LeagueStanding(
    this.name,
    this.weekPoints,
    this.totalPoints,
    this.isYou,
  );
  final String name;
  final int weekPoints, totalPoints;
  final bool isYou;
}

/// A private ranking among friends, joined with a six-character code.
class League {
  const League({
    required this.id,
    required this.name,
    required this.code,
    required this.standings,
  });
  final String id, name, code;
  final List<LeagueStanding> standings;
  factory League.fromJson(Map<String, dynamic> j) => League(
    id: j['id'],
    name: j['name'],
    code: j['code'],
    standings: (j['standings'] as List? ?? [])
        .map(
          (e) => LeagueStanding(
            e['name'],
            (e['week_points'] as num).toInt(),
            (e['total_points'] as num).toInt(),
            e['is_you'] == true,
          ),
        )
        .toList(),
  );
}

class JuryNotice {
  JuryNotice({
    required this.id,
    required this.title,
    required this.body,
    this.read = false,
  });
  final String id, title, body;
  bool read;
  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'body': body,
    'read': read,
  };
  factory JuryNotice.fromJson(Map<String, dynamic> j) => JuryNotice(
    id: j['id'],
    title: j['title'],
    body: j['body'],
    read: j['read'] ?? false,
  );
}

class PlayerData {
  PlayerData({
    required this.id,
    required this.name,
    List<CaseRecord>? history,
    List<JuryNotice>? notices,
    this.haptics = true,
    this.notifications = true,
    this.emailDigest = false,
    this.isAdmin = false,
    this.suspended = false,
    this.round,
  }) : history = history ?? [],
       notices = notices ?? [];
  final String id;
  String name;
  List<CaseRecord> history;
  List<JuryNotice> notices;
  bool haptics, notifications;

  /// Opted in to the daily case email.
  bool emailDigest;

  /// Both are decided by the server and are read-only to the client. The app
  /// only uses them to decide what to show; every admin action is re-checked in
  /// the database.
  final bool isAdmin, suspended;
  JuryRound? round;
  int get points => history.fold(0, (sum, r) => sum + r.points);
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'history': history.map((e) => e.toJson()).toList(),
    'notices': notices.map((e) => e.toJson()).toList(),
    'haptics': haptics,
    'notifications': notifications,
    'email_digest': emailDigest,
    'is_admin': isAdmin,
    'suspended': suspended,
    'round': round?.toJson(),
  };
  factory PlayerData.fromJson(Map<String, dynamic> j) => PlayerData(
    id: j['id'],
    name: j['name'],
    history: (j['history'] as List? ?? [])
        .map((e) => CaseRecord.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
    notices: (j['notices'] as List? ?? [])
        .map((e) => JuryNotice.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
    haptics: j['haptics'] ?? true,
    notifications: j['notifications'] ?? true,
    emailDigest: j['email_digest'] ?? false,
    isAdmin: j['is_admin'] ?? false,
    suspended: j['suspended'] ?? false,
    round: j['round'] == null
        ? null
        : JuryRound.fromJson(Map<String, dynamic>.from(j['round'])),
  );
}

class RankingEntry {
  const RankingEntry(this.name, this.points, this.cases);
  final String name;
  final int points, cases;
}

/// The account exists but its email address is not confirmed yet. This is a
/// state to guide the user through, not an error to show in red.
class EmailConfirmationPending implements Exception {
  const EmailConfirmationPending(this.email);
  final String email;
}

class JuryException implements Exception {
  const JuryException(this.message);
  final String message;
  @override
  String toString() => message;
}
