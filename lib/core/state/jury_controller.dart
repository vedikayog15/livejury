import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/admin_repository.dart';
import '../data/demo_repository.dart';
import '../data/jury_repository.dart';
import '../data/demo_cases.dart';
import '../data/mini_cases.dart';
import '../models/progress.dart';
import '../models/models.dart';

class JuryController extends ChangeNotifier {
  JuryController({
    required this.demoRepository,
    this.cloudRepository,
    this.adminRepository,
    this.configurationError,
    this.simulationInterval = const Duration(milliseconds: 850),
  }) {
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
    _reply?.cancel();
    _poll?.cancel();
    await _roomSubscription?.cancel();
  });
  final DemoRepository demoRepository;
  final JuryRepository? cloudRepository;
  final AdminRepository? adminRepository;
  final String? configurationError;
  final Duration simulationInterval;
  JuryRepository? _repository;
  PlayerData? player;
  List<CaseFile> cases = demoCases;
  List<RankingEntry> leaders = [];

  /// Today's sixty-second case, the same for everyone.
  MiniCase mini = miniForDay(indiaToday());
  List<League> myLeagues = [];

  /// Results of solo verdicts given this session, for the reveal screen.
  final Map<String, SoloResult> soloResults = {};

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
  Timer? _simulation, _reply, _poll;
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

  /// Gives a solo verdict on a case, today's case or today's mini.
  Future<SoloResult?> giveSoloVerdict(
    String caseKey,
    Decision decision, {
    String reason = '',
    int reviewed = 0,
  }) async {
    SoloResult? result;
    final ok = await perform(() async {
      final r = await _repository!.submitSolo(
        caseKey,
        decision,
        reason: reason,
        reviewed: reviewed,
      );
      soloResults[caseKey] = r;
      result = r;
      // The server owns history and points; refresh so streaks and tiers move.
      if (!_repository!.isDemo) player = await _repository!.loadPlayer();
      if (player?.haptics ?? false) HapticFeedback.mediumImpact();
    });
    return ok ? result : null;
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
  }

  Future<void> refreshQuietly() async {
    if (_disposed || room == null || _refreshing || busy) return;
    _refreshing = true;
    final id = room!.id;
    try {
      final updated = await _repository!.refreshRoom(id);
      if (!_disposed && room?.id == id) {
        player!.round = updated;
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
  });
  Future<bool> sendMessage() => perform(() async {
    final id = room!.id;
    await _repository!.sendMessage(id, chatDraft, attachedExhibit);
    chatDraft = '';
    attachedExhibit = null;
    await _refreshRound();
    if (isDemo) {
      _reply?.cancel();
      _reply = Timer(const Duration(seconds: 2), () async {
        if (!_disposed &&
            room?.id == id &&
            room?.stage == RoundStage.deliberation) {
          await demoRepository.addReply(id);
          _emit();
        }
      });
    }
  });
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
    _reply?.cancel();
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
        _reply?.cancel();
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
    _reply?.cancel();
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
