import 'dart:async';
import 'dart:math';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../conversation/room_talk.dart';
import '../data/admin_repository.dart';
import '../data/demo_repository.dart';
import '../data/jury_repository.dart';
import '../data/demo_cases.dart';
import '../data/mini_cases.dart';
import '../models/progress.dart';
import '../models/models.dart';
import '../models/play.dart';

class JuryController extends ChangeNotifier {
  JuryController({
    required this.demoRepository,
    this.cloudRepository,
    this.adminRepository,
    this.configurationError,
    this.simulationInterval = const Duration(milliseconds: 850),
    this.talkPace = const Duration(seconds: 1),
    Random? random,
  }) : _random = random ?? Random() {
    _recoverySubscription = cloudRepository?.passwordRecoveryEvents.listen(
      (_) {
        recoveryRequired = true;
        error = null;
        _emit();
      },
      // A link that was already used, has expired, or was cut short by the
      // mail app arrives as an error rather than a session.
      onError: (Object _) {
        error =
            'That email link has expired or was already used. Request a new one from the sign-in screen.';
        _emit();
      },
    );
    // A confirmation link signs the user in behind the sign-in form; pick the
    // new session up so they land in the lobby instead of a stale form.
    _signedInSubscription = cloudRepository?.signedInEvents.listen((_) {
      if (player == null && !recoveryRequired && !busy) {
        confirmationEmail = null;
        restoreCloud();
      }
    }, onError: (Object _) {});
  }
  StreamSubscription<void>? _signedInSubscription;

  /// Set when an account is waiting for its email confirmation, so the sign-in
  /// screen can explain what to do and offer to resend the link.
  String? confirmationEmail;
  bool recoveryRequired = false;
  StreamSubscription<void>? _recoverySubscription;
  Future<bool> updatePassword(String password) => perform(() async {
    if (cloudRepository == null || !recoveryRequired) {
      throw const JuryException(
        'Open the recovery link from your email first.',
      );
    }
    if (password.length < 8) {
      throw const JuryException('Use at least 8 characters.');
    }
    await cloudRepository!.updatePassword(password);
    await cloudRepository!.signOut();
    recoveryRequired = false;
    player = null;
    _repository = null;
    _simulation?.cancel();
    _stopTalk();
    _poll?.cancel();
    await _roomSubscription?.cancel();
  });
  final DemoRepository demoRepository;
  final JuryRepository? cloudRepository;
  final AdminRepository? adminRepository;
  final String? configurationError;
  final Duration simulationInterval;

  /// How fast simulated jurors talk: one second is natural speed. Zero posts
  /// their messages at once, with no typing and no prompts when quiet.
  final Duration talkPace;
  final Random _random;
  JuryRepository? _repository;
  PlayerData? player;
  List<CaseFile> cases = demoCases;
  List<RankingEntry> leaders = [];

  /// Today's sixty-second case, the same for everyone.
  MiniCase mini = miniForDay(indiaToday());
  List<League> myLeagues = [];

  /// Results of solo verdicts given this session, for the reveal screen.
  final Map<String, SoloResult> soloResults = {};

  /// Holdouts played this session, for the reveal screen.
  final Map<String, HoldoutScore> holdoutScores = {};

  /// Jurors typing right now: simulated ones in a demo room, real ones as
  /// their devices announce it.
  final Set<String> typing = {};

  /// The message the player is answering, quoted above their next message.
  String? replyingTo;

  /// The latest weekly case. (Stored with a release date, as `daily_release_date`.)
  CaseFile? get dailyCase {
    final daily = cases.where((c) => c.dailyReleaseDate != null).toList()
      ..sort((a, b) => b.dailyReleaseDate!.compareTo(a.dailyReleaseDate!));
    return daily.isEmpty ? null : daily.first;
  }

  /// The weekly case is "this week's" for seven days after release.
  bool get weeklyIsCurrent {
    final release = DateTime.tryParse(dailyCase?.dailyReleaseDate ?? '');
    if (release == null) return false;
    final age = indiaToday()
        .difference(DateTime.utc(release.year, release.month, release.day))
        .inDays;
    return age >= 0 && age < 7;
  }

  /// This juror's solo or mini verdict on a case, if they gave one.
  CaseRecord? soloRecordFor(String caseKey) => player?.history
      .where((r) => r.caseId == caseKey && !r.isRoom)
      .firstOrNull;
  Streak get streak => streakFor(player?.history ?? const []);
  bool busy = false;
  String? error;
  bool _disposed = false;
  bool _refreshing = false;
  bool _refreshingCases = false;
  Timer? _simulation, _poll;
  StreamSubscription<void>? _roomSubscription;
  final Set<String> mutedJurors = {};
  String chatDraft = '', reasonDraft = '';
  String? attachedExhibit;
  bool get signedIn => player != null;
  bool get isDemo => _repository?.isDemo ?? true;
  bool get cloudAvailable => cloudRepository != null;

  /// Admin is a cloud-only, server-decided capability. This only gates what the
  /// app offers; the database re-checks it on every admin call.
  bool get isAdmin => !isDemo && (player?.isAdmin ?? false);
  bool get suspended => player?.suspended ?? false;

  /// Non-null only while a cloud admin is signed in.
  AdminRepository? get admin => isAdmin ? adminRepository : null;

  /// Reloads the player after an admin action, so a change to your own row —
  /// demoting yourself, say — is reflected immediately.
  Future<bool> adminAction(Future<void> Function(AdminRepository a) action) =>
      perform(() async {
        final a = admin;
        if (a == null) {
          throw const JuryException('Administrator access required.');
        }
        await action(a);
        player = await cloudRepository!.loadPlayer();
      });
  JuryRound? get room => player?.round;
  CaseFile get currentCase =>
      cases.firstWhere((c) => c.id == room?.caseId, orElse: () => cases.first);
  int get unread => player?.notices.where((n) => !n.read).length ?? 0;
  String get resumeRoute => switch (room?.stage) {
    RoundStage.waiting => '/room',
    RoundStage.briefing ||
    RoundStage.initialVote => room?.initial == null ? '/case' : '/discussion',
    RoundStage.deliberation => '/discussion',
    RoundStage.finalVote => '/vote',
    RoundStage.complete => '/result',
    RoundStage.cancelled => '/room',
    null => '/home',
  };
  void _emit() {
    if (!_disposed) notifyListeners();
  }

  void clearError() {
    error = null;
    _emit();
  }

  Future<bool> perform(Future<void> Function() action) async {
    if (busy || _disposed) return false;
    busy = true;
    error = null;
    _emit();
    try {
      await action().timeout(const Duration(seconds: 20));
      return true;
    } on EmailConfirmationPending catch (e) {
      confirmationEmail = e.email;
      return false;
    } catch (e) {
      error = switch (e) {
        JuryException() => e.message,
        AuthException(code: 'otp_expired') =>
          'That code is wrong or has expired. Check the latest email, or send a new code.',
        AuthException(code: 'over_email_send_rate_limit') =>
          'Too many emails were sent just now. Wait a few minutes, then try again.',
        AuthException() => e.message,
        PostgrestException() => e.message,
        TimeoutException() =>
          'The connection took too long. Check your connection and try again.',
        _ =>
          'We could not complete that action. Check your connection and try again.',
      };
      return false;
    } finally {
      busy = false;
      _emit();
    }
  }

  Future<bool> signIn({
    bool demo = false,
    String? email,
    String? password,
    String? name,
    bool create = false,
  }) => perform(() async {
    final repo = demo ? demoRepository : cloudRepository;
    if (repo == null) {
      throw const JuryException(
        'Accounts are unavailable right now. Check your connection and try again shortly.',
      );
    }
    confirmationEmail = null;
    final p = await repo.signIn(
      email: email,
      password: password,
      name: name,
      create: create,
    );
    await _enter(repo, p);
  });

  /// Finishes signing in once the account has a session.
  Future<void> _enter(JuryRepository repo, PlayerData p) async {
    final files = await repo.loadCases();
    if (files.isEmpty) {
      throw const JuryException(
        'The case library is empty. Apply the Supabase seed migration, then sign in again.',
      );
    }
    _repository = repo;
    player = p;
    cases = files;
    _watch();
    leaders = await repo.rankings();
    await _loadMini(repo);
  }

  Future<void> _loadMini(JuryRepository repo) async {
    try {
      mini = await repo.todayMini();
    } catch (_) {
      // The local library has the same rotation, so the day still has a mini.
      mini = miniForDay(indiaToday());
    }
  }

  /// Gives a solo verdict on a case, today's case or today's mini, with an
  /// optional guess at how many agree and the score of a Holdout.
  Future<SoloResult?> giveSoloVerdict(
    String caseKey,
    Decision decision, {
    String reason = '',
    int reviewed = 0,
    int? guess,
    HoldoutScore? game,
  }) async {
    SoloResult? result;
    final ok = await perform(() async {
      final r = await _repository!.submitSolo(
        caseKey,
        decision,
        reason: reason,
        reviewed: reviewed,
        guess: guess,
        game: game?.toJson(),
      );
      soloResults[caseKey] = r;
      if (game != null) holdoutScores[caseKey] = game;
      result = r;
      // The server owns history and points; refresh so streaks and tiers move.
      if (!_repository!.isDemo) player = await _repository!.loadPlayer();
      if (player?.haptics ?? false) HapticFeedback.mediumImpact();
    });
    return ok ? result : null;
  }

  /// A second look at a weekly verdict once its late evidence is in.
  Future<SoloResult?> revisitVerdict(
    String caseKey,
    Decision decision, {
    required String reason,
    int reviewed = 0,
    HoldoutScore? game,
  }) async {
    SoloResult? result;
    final ok = await perform(() async {
      final r = await _repository!.revisitSolo(
        caseKey,
        decision,
        reason: reason,
        reviewed: reviewed,
        game: game?.toJson(),
      );
      soloResults[caseKey] = r;
      if (game != null) holdoutScores[caseKey] = game;
      result = r;
      if (!_repository!.isDemo) player = await _repository!.loadPlayer();
      if (player?.haptics ?? false) HapticFeedback.mediumImpact();
    });
    return ok ? result : null;
  }

  // ---------------------------------------------------------------------
  // Friend challenges

  /// A challenge code from the link that opened the app, until it is shown.
  String? pendingChallenge;

  /// The challenge being answered, with both verdicts once given.
  FriendChallenge? challenge;

  /// Notes a challenge code from a link, if it looks like one.
  void openChallengeLink(String? code) {
    final c = code?.trim().toUpperCase();
    if (c == null || !RegExp(r'^[A-Z0-9]{8}$').hasMatch(c)) return;
    pendingChallenge = c;
    _emit();
  }

  /// Loads the pending challenge, signed in or not. Quietly null when the
  /// code is unknown or the connection fails.
  Future<FriendChallenge?> loadChallenge() async {
    final code = pendingChallenge ?? challenge?.code;
    final repo = _repository ?? cloudRepository;
    if (code == null || repo == null) return null;
    try {
      challenge = await repo.challenge(code);
    } catch (_) {
      challenge = null;
    }
    _emit();
    return challenge;
  }

  /// The link to send a friend for this juror's verdict on [caseKey].
  Future<String?> createChallenge(String caseKey) async {
    String? link;
    final ok = await perform(() async {
      link = challengeLink(await _repository!.createChallenge(caseKey));
    });
    return ok ? link : null;
  }

  /// Answers the open challenge once the player has decided its case, so the
  /// sender's verdict can be shown beside theirs.
  Future<void> answerChallengeFor(String caseKey) async {
    final c = challenge;
    final repo = _repository;
    if (c == null || repo == null || c.caseId != caseKey || c.isMine) return;
    // Once per challenge, however many screens show the result.
    if (!_answeredChallenges.add(c.code)) return;
    try {
      challenge = await repo.answerChallenge(c.code);
      pendingChallenge = null;
      _emit();
    } catch (_) {
      // The verdict stands either way; the comparison appears next time.
      _answeredChallenges.remove(c.code);
    }
  }

  final _answeredChallenges = <String>{};

  void dismissChallenge() {
    pendingChallenge = null;
    challenge = null;
    _emit();
  }

  /// How everyone voted on a case. Quietly null when offline.
  Future<CaseSplit?> loadSplit(String caseKey) async {
    try {
      return await _repository?.caseSplit(caseKey);
    } catch (_) {
      return null;
    }
  }

  Future<bool> loadLeagues() => perform(() async {
    myLeagues = await _repository!.leagues();
  });
  Future<String?> createLeague(String name) async {
    String? code;
    final ok = await perform(() async {
      code = await _repository!.createLeague(name.trim());
      myLeagues = await _repository!.leagues();
    });
    return ok ? code : null;
  }

  Future<bool> joinLeague(String code) => perform(() async {
    await _repository!.joinLeague(code.trim().toUpperCase());
    myLeagues = await _repository!.leagues();
  });
  Future<bool> leaveLeague(String id) => perform(() async {
    await _repository!.leaveLeague(id);
    myLeagues = await _repository!.leagues();
  });

  Future<bool> setEmailDigest(bool on) => perform(() async {
    final old = player!.emailDigest;
    player!.emailDigest = on;
    try {
      await _repository!.savePlayer(player!);
    } catch (_) {
      player!.emailDigest = old;
      rethrow;
    }
  });

  /// Confirms a new account with the code from its welcome email, then signs
  /// straight in.
  Future<bool> confirmEmail(String code) => perform(() async {
    final email = confirmationEmail;
    if (cloudRepository == null || email == null) return;
    await cloudRepository!.verifySignupCode(email, code);
    confirmationEmail = null;
    await _enter(cloudRepository!, await cloudRepository!.loadPlayer());
  });

  /// The address a password-reset code was sent to, while the user enters it.
  String? recoveryEmail;

  /// Checks the reset code. A valid code opens the new-password step.
  Future<bool> verifyRecoveryCode(String code) => perform(() async {
    final email = recoveryEmail;
    if (cloudRepository == null || email == null) return;
    await cloudRepository!.verifyRecoveryCode(email, code);
    recoveryEmail = null;
    recoveryRequired = true;
  });
  void cancelCodeEntry() {
    recoveryEmail = null;
    confirmationEmail = null;
    error = null;
    _emit();
  }

  Future<void> restoreCloud() async {
    if (cloudRepository?.currentUserId == null) return;
    await perform(() async {
      final p = await cloudRepository!.loadPlayer();
      final files = await cloudRepository!.loadCases();
      if (files.isEmpty) return;
      _repository = cloudRepository;
      player = p;
      cases = files;
      _watch();
      await _loadMini(cloudRepository!);
    });
  }

  Future<void> refreshCaseLibrary() async {
    final repo = _repository;
    final userId = player?.id;
    if (_disposed || repo == null || repo.isDemo || _refreshingCases) return;
    _refreshingCases = true;
    try {
      final files = await repo.loadCases().timeout(const Duration(seconds: 12));
      if (!_disposed &&
          identical(repo, _repository) &&
          player?.id == userId &&
          files.isNotEmpty) {
        cases = files;
        _emit();
      }
    } catch (_) {
      // The cached library still supports play while the refresh is retried on
      // the next lobby visit or foreground activation.
    } finally {
      _refreshingCases = false;
    }
  }

  Future<bool> resetPassword(String email) => perform(() async {
    if (cloudRepository == null) {
      throw const JuryException(
        'Accounts are unavailable right now. Check your connection and try again shortly.',
      );
    }
    await cloudRepository!.resetPassword(email);
    recoveryEmail = email;
  });
  Future<bool> resendConfirmation() => perform(() async {
    final email = confirmationEmail;
    if (cloudRepository == null || email == null) return;
    await cloudRepository!.resendConfirmation(email);
  });
  Future<bool> openRoom(
    CaseFile file, {
    bool private = false,
    String? code,
  }) => perform(() async {
    if (code != null && !RegExp(r'^[A-Z0-9]{6}$').hasMatch(code)) {
      throw const JuryException('Enter a six-character room code.');
    }
    final repo = _repository!;
    final nextRound = await repo.openRoom(
      file.id,
      private: private,
      code: code,
    );
    if (!cases.any((file) => file.id == nextRound.caseId)) {
      final updated = await repo.loadCases();
      if (!updated.any((file) => file.id == nextRound.caseId)) {
        throw const JuryException(
          'The case file is unavailable. Reopen the app to resume your room.',
        );
      }
      cases = updated;
    }
    player!.round = nextRound;
    chatDraft = '';
    reasonDraft = '';
    attachedExhibit = null;
    replyingTo = null;
    mutedJurors.clear();
    _watch();
  });
  void _watch() {
    _simulation?.cancel();
    _poll?.cancel();
    _roomSubscription?.cancel();
    final r = room;
    if (r == null) return;
    _roomSubscription = _repository!
        .watchRoom(r.id)
        .listen(
          (_) => refreshQuietly(),
          onError: (Object _) {
            error = 'Live updates paused. Reconnecting; you can also retry.';
            _emit();
          },
        );
    if (isDemo && r.stage == RoundStage.waiting) {
      _simulation = Timer.periodic(simulationInterval, (timer) async {
        if (_disposed ||
            room?.id != r.id ||
            room!.jurors.length >= 6 ||
            room!.stage != RoundStage.waiting) {
          timer.cancel();
          return;
        }
        await demoRepository.addSimulatedJuror(r.id);
        _emit();
      });
    }
    if (!isDemo) {
      _poll = Timer.periodic(
        const Duration(seconds: 5),
        (_) => refreshQuietly(),
      );
    }
    unawaited(_syncTalk());
  }

  Future<void> refreshQuietly() async {
    if (_disposed || room == null || _refreshing || busy) return;
    _refreshing = true;
    final id = room!.id;
    try {
      final updated = await _repository!.refreshRoom(id);
      if (!_disposed && room?.id == id) {
        final seen = room!.messages.length;
        player!.round = updated;
        // Whoever just posted has stopped typing.
        for (final m in updated.messages.skip(seen)) {
          typing.remove(m.senderId);
        }
        unawaited(_syncTalk());
        if (updated.stage == RoundStage.complete) {
          player = await _repository!.loadPlayer();
        }
        _emit();
      }
    } catch (_) {
      error = 'Room updates are unavailable. Check your connection and retry.';
      _emit();
    } finally {
      _refreshing = false;
    }
  }

  Future<bool> refresh() => perform(() async {
    if (room != null) player!.round = await _repository!.refreshRoom(room!.id);
    player = await _repository!.loadPlayer();
  });
  Future<void> _refreshRound() async {
    player!.round = await _repository!.refreshRoom(room!.id);
  }

  Future<bool> startCase() => perform(() async {
    await _repository!.startRoom(room!.id);
    await _refreshRound();
  });
  Future<bool> markReviewed(Exhibit exhibit) => perform(() async {
    await _repository!.review(room!.id, exhibit.id);
    await _refreshRound();
  });
  Future<bool> castVote(
    Decision choice, {
    bool finalVote = false,
    String reason = '',
  }) => perform(() async {
    await _repository!.vote(
      room!.id,
      choice,
      finalVote: finalVote,
      reason: reason,
    );
    await _refreshRound();
    await _syncTalk();
    if (player!.haptics) {
      unawaited(HapticFeedback.selectionClick().catchError((Object _) {}));
    }
    if (finalVote && room!.stage == RoundStage.complete) {
      player = await _repository!.loadPlayer();
      leaders = await _repository!.rankings();
    }
  });
  Future<bool> beginFinal() => perform(() async {
    await _repository!.beginFinalVote(room!.id);
    await _refreshRound();
    _stopTalk();
  });
  Future<bool> sendMessage() => perform(() async {
    final id = room!.id;
    await _repository!.sendMessage(
      id,
      chatDraft,
      attachedExhibit,
      replyTo: replyingTo,
    );
    chatDraft = '';
    attachedExhibit = null;
    replyingTo = null;
    await _refreshRound();
    final r = room;
    if (isDemo && r?.id == id && r!.stage == RoundStage.deliberation) {
      final mine = r.messages.lastWhere((m) => m.senderId == player!.id);
      // The room answers the newest message; older plans are dropped.
      _beats.clear();
      await _queue(_talk(r).respond(mine, r.initial));
    }
  });

  /// Sets or clears this juror's reaction to a message.
  Future<bool> react(String messageId, Reaction? reaction) => perform(() async {
    await _repository!.react(room!.id, messageId, reaction);
    await _refreshRound();
  });
  void replyTo(String? messageId) {
    replyingTo = messageId;
    _emit();
  }

  /// Called as the player types, so other jurors in a real room see it.
  void noteTyping() {
    final r = room;
    if (r == null || isDemo || r.stage != RoundStage.deliberation) return;
    final now = DateTime.now();
    if (_typedAt != null &&
        now.difference(_typedAt!) < const Duration(seconds: 2)) {
      return;
    }
    _typedAt = now;
    unawaited(_repository!.announceTyping(r.id).catchError((Object _) {}));
  }

  // ---------------------------------------------------------------------
  // The room's conversation.

  final List<Beat> _beats = [];
  Timer? _beatTimer, _idleTimer;
  bool _talking = false;
  StreamSubscription<String>? _typingSubscription;
  String? _typingRoom;
  final Map<String, Timer> _typingExpiry = {};
  DateTime? _typedAt;

  RoomTalk _talk(JuryRound r) => RoomTalk(
    currentCase,
    r,
    playerName: player!.name.split(' ').first,
    random: _random,
  );
  Duration _paced(Duration d) => d * (talkPace.inMilliseconds / 1000);

  /// Starts or stops the conversation to match the room's stage.
  Future<void> _syncTalk() async {
    final r = room;
    if (_disposed || r == null || r.stage != RoundStage.deliberation) {
      _stopTalk();
      return;
    }
    if (isDemo) {
      // A fresh discussion opens with the jurors' own exchange.
      if (r.sim['leans'] == null && _beats.isEmpty && !_talking) {
        await _queue(_talk(r).opening());
      }
    } else if (_typingRoom != r.id) {
      await _typingSubscription?.cancel();
      _typingRoom = r.id;
      _typingSubscription = _repository!.typingIn(r.id).listen((id) {
        if (id == player?.id) return;
        typing.add(id);
        _typingExpiry[id]?.cancel();
        _typingExpiry[id] = Timer(const Duration(seconds: 4), () {
          typing.remove(id);
          _emit();
        });
        _emit();
      }, onError: (Object _) {});
    }
  }

  Future<void> _queue(List<Beat> beats) async {
    _beats.addAll(beats);
    _idleTimer?.cancel();
    if (talkPace == Duration.zero) {
      // Immediate: post everything now, in order.
      final r = room;
      while (_beats.isNotEmpty && r != null) {
        await demoRepository.postSimMessage(r.id, _beats.removeAt(0));
      }
      _emit();
      return;
    }
    if (!_talking) _next();
  }

  void _next() {
    final r = room;
    if (_disposed ||
        r == null ||
        !isDemo ||
        r.stage != RoundStage.deliberation ||
        _beats.isEmpty) {
      _talking = false;
      if (!_disposed && r?.stage == RoundStage.deliberation && isDemo) {
        _idleTimer?.cancel();
        _idleTimer = Timer(_paced(const Duration(seconds: 30)), () {
          final room = this.room;
          if (room == null || room.stage != RoundStage.deliberation) return;
          final beat = _talk(room).nudge();
          if (beat != null) _queue([beat]);
        });
      }
      return;
    }
    _talking = true;
    final beat = _beats.removeAt(0);
    typing.add(beat.jurorId);
    _emit();
    _beatTimer = Timer(_paced(beat.typing), () async {
      typing.remove(beat.jurorId);
      if (_disposed || room?.id != r.id) return;
      await demoRepository.postSimMessage(r.id, beat);
      if (player?.haptics ?? false) {
        unawaited(HapticFeedback.lightImpact().catchError((Object _) {}));
      }
      _emit();
      _beatTimer = Timer(
        _paced(Duration(milliseconds: 500 + _random.nextInt(600))),
        _next,
      );
    });
  }

  void _stopTalk() {
    _beatTimer?.cancel();
    _idleTimer?.cancel();
    _beats.clear();
    _talking = false;
    typing.clear();
    _typingSubscription?.cancel();
    _typingSubscription = null;
    _typingRoom = null;
    for (final t in _typingExpiry.values) {
      t.cancel();
    }
    _typingExpiry.clear();
  }

  void attach(String? id) {
    attachedExhibit = id;
    _emit();
  }

  void toggleMute(String id) {
    if (!mutedJurors.add(id)) mutedJurors.remove(id);
    _emit();
  }

  Future<bool> report(String messageId) => perform(() async {
    await _repository!.reportMessage(room!.id, messageId);
  });
  Future<bool> leave() => perform(() async {
    await _repository!.leaveRoom(room!.id);
    player!.round = null;
    _simulation?.cancel();
    _stopTalk();
    _poll?.cancel();
    await _roomSubscription?.cancel();
  });
  Future<bool> updateProfile(String name, bool haptics, bool notifications) =>
      perform(() async {
        if (name.trim().length < 2 || name.trim().length > 30) {
          throw const JuryException(
            'Choose a display name of 2–30 characters.',
          );
        }
        final old = player!.toJson();
        player!.name = name.trim();
        player!.haptics = haptics;
        player!.notifications = notifications;
        try {
          await _repository!.savePlayer(player!);
        } catch (_) {
          player = PlayerData.fromJson(old);
          rethrow;
        }
      });
  Future<bool> markNoticesRead() => perform(() async {
    final old = player!.notices.map((n) => n.read).toList();
    for (final n in player!.notices) {
      n.read = true;
    }
    try {
      await _repository!.savePlayer(player!);
    } catch (_) {
      for (var i = 0; i < old.length; i++) {
        player!.notices[i].read = old[i];
      }
      rethrow;
    }
  });
  Future<bool> loadRankings() => perform(() async {
    leaders = await _repository!.rankings();
  });
  Future<bool> signOut() => _endSession((r) => r.signOut());
  Future<bool> deleteAccount() => _endSession((r) => r.deleteAccount());
  Future<bool> _endSession(Future<void> Function(JuryRepository) end) =>
      perform(() async {
        _simulation?.cancel();
        _stopTalk();
        _poll?.cancel();
        await _roomSubscription?.cancel();
        await end(_repository!);
        player = null;
        _repository = null;
        chatDraft = '';
        reasonDraft = '';
      });
  @override
  void dispose() {
    _disposed = true;
    _recoverySubscription?.cancel();
    _signedInSubscription?.cancel();
    _simulation?.cancel();
    _stopTalk();
    _poll?.cancel();
    _roomSubscription?.cancel();
    demoRepository.dispose();
    cloudRepository?.dispose();
    super.dispose();
  }
}

class JuryScope extends InheritedNotifier<JuryController> {
  const JuryScope({
    super.key,
    required JuryController controller,
    required super.child,
  }) : super(notifier: controller);
  static JuryController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<JuryScope>()!.notifier!;
}
