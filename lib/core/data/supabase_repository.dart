import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/models.dart';
import '../models/progress.dart';
import 'mini_cases.dart';
import 'jury_repository.dart';

/// Cloud operations mirror DemoRepository. All authority-bearing mutations are
/// transactional Postgres functions, with membership and phase checks on server.
class SupabaseRepository implements JuryRepository {
  SupabaseRepository(this.client);
  final SupabaseClient client;
  final List<RealtimeChannel> _channels = [];
  @override
  bool get isDemo => false;
  @override
  Stream<void> get passwordRecoveryEvents => client.auth.onAuthStateChange
      .where((event) => event.event == AuthChangeEvent.passwordRecovery)
      .map((_) {});

  /// Sessions created outside the sign-in form, such as by tapping the
  /// confirmation link in a sign-up email.
  @override
  Stream<void> get signedInEvents => client.auth.onAuthStateChange
      .where((event) => event.event == AuthChangeEvent.signedIn)
      .map((_) {});
  @override
  Future<void> updatePassword(String password) async {
    await client.auth.updateUser(UserAttributes(password: password));
  }

  @override
  String? get currentUserId => client.auth.currentUser?.id;
  @override
  Future<PlayerData> signIn({
    String? email,
    String? password,
    String? name,
    bool create = false,
  }) async {
    if (create) {
      final response = await client.auth.signUp(
        email: email!,
        password: password!,
        data: {'display_name': name},
      );
      // Supabase answers a sign-up for an existing address with an empty
      // identity list and sends no email, so say so instead of waiting for a
      // code that will never arrive.
      if (response.user?.identities?.isEmpty ?? false) {
        throw const JuryException(
          'An account with this email already exists. Sign in instead, or use Forgot password?',
        );
      }
      if (response.session == null) throw EmailConfirmationPending(email);
    } else {
      try {
        await client.auth.signInWithPassword(
          email: email!,
          password: password!,
        );
      } on AuthException catch (e) {
        if (e.code == 'email_not_confirmed') {
          // Send a fresh code so the code step has something to accept.
          await client.auth.resend(type: OtpType.signup, email: email!);
          throw EmailConfirmationPending(email);
        }
        rethrow;
      }
    }
    return loadPlayer();
  }

  @override
  Future<void> resendConfirmation(String email) =>
      client.auth.resend(type: OtpType.signup, email: email);

  /// Emails carry a six-digit code rather than a link, so they work on any
  /// device and never depend on redirect settings.
  @override
  Future<void> verifySignupCode(String email, String code) =>
      client.auth.verifyOTP(email: email, token: code, type: OtpType.signup);
  @override
  Future<void> resetPassword(String email) =>
      client.auth.resetPasswordForEmail(email);
  @override
  Future<void> verifyRecoveryCode(String email, String code) =>
      client.auth.verifyOTP(email: email, token: code, type: OtpType.recovery);
  @override
  Future<PlayerData> loadPlayer() async => PlayerData.fromJson(
    Map<String, dynamic>.from(await client.rpc('jury_player_snapshot')),
  );
  @override
  Future<void> savePlayer(PlayerData player) async {
    await client
        .from('profiles')
        .update({
          'display_name': player.name,
          'haptics': player.haptics,
          'notifications': player.notifications,
          'email_digest': player.emailDigest,
        })
        .eq('id', currentUserId!);
    final ids = player.notices.where((n) => n.read).map((n) => n.id).toList();
    if (ids.isNotEmpty) {
      await client
          .from('notifications')
          .update({'read': true})
          .eq('user_id', currentUserId!)
          .inFilter('id', ids);
    }
  }

  @override
  Future<List<CaseFile>> loadCases() async {
    const pageSize = 200;
    final cases = <CaseFile>[];
    String? lastId;
    while (true) {
      var query = client.from('cases').select('id,payload,daily_release_date');
      if (lastId != null) query = query.gt('id', lastId);
      final rows = await query.order('id').limit(pageSize);
      cases.addAll(
        rows.map(
          (row) => CaseFile.fromJson({
            ...Map<String, dynamic>.from(row['payload']),
            'daily_release_date': row['daily_release_date'],
          }),
        ),
      );
      if (rows.length < pageSize) break;
      lastId = rows.last['id'] as String;
    }
    cases.sort((a, b) {
      final dateOrder = (b.dailyReleaseDate ?? '').compareTo(
        a.dailyReleaseDate ?? '',
      );
      return dateOrder == 0 ? a.id.compareTo(b.id) : dateOrder;
    });
    return cases;
  }

  @override
  Future<JuryRound> openRoom(
    String caseId, {
    bool private = false,
    String? code,
  }) async {
    final id = await client.rpc(
      'jury_open_room',
      params: {'p_case_id': caseId, 'p_private': private, 'p_code': code},
    );
    return refreshRoom(id as String);
  }

  @override
  Future<JuryRound> refreshRoom(String id) async => JuryRound.fromJson(
    Map<String, dynamic>.from(
      await client.rpc('jury_room_snapshot', params: {'p_room': id}),
    ),
  );
  @override
  Future<void> leaveRoom(String id) async =>
      await client.rpc('jury_leave_room', params: {'p_room': id});
  @override
  Future<void> startRoom(String id) async =>
      await client.rpc('jury_start_room', params: {'p_room': id});
  @override
  Future<void> review(String roomId, String exhibitId) async => await client
      .rpc('jury_review', params: {'p_room': roomId, 'p_exhibit': exhibitId});
  @override
  Future<void> vote(
    String roomId,
    Decision decision, {
    bool finalVote = false,
    String reason = '',
  }) async => await client.rpc(
    'jury_vote',
    params: {
      'p_room': roomId,
      'p_choice': decision.name,
      'p_final': finalVote,
      'p_reason': reason,
    },
  );
  @override
  Future<void> beginFinalVote(String roomId) async =>
      await client.rpc('jury_begin_final', params: {'p_room': roomId});
  @override
  Future<void> sendMessage(
    String roomId,
    String body,
    String? exhibitId, {
    String? replyTo,
  }) async {
    final params = {'p_room': roomId, 'p_body': body, 'p_exhibit': exhibitId};
    await _withFallback(
      () => client.rpc(
        'jury_send_message',
        params: {...params, 'p_reply': ?replyTo},
      ),
      () => client.rpc('jury_send_message', params: params),
    );
  }

  @override
  Future<void> react(String roomId, String messageId, Reaction? reaction) =>
      _withFallback(
        () => client.rpc(
          'jury_react',
          params: {
            'p_room': roomId,
            'p_message': messageId,
            'p_kind': reaction?.name,
          },
        ),
        () async => throw const JuryException(
          'Reactions arrive with the next server update.',
        ),
      );

  /// Typing is a broadcast between the jurors' devices: nothing is stored,
  /// and only the sender's id travels.
  final Map<String, RealtimeChannel> _typing = {};
  final Map<String, StreamController<String>> _typers = {};
  RealtimeChannel _typingChannel(String roomId) => _typing[roomId] ??= () {
    final channel = client.channel('jury-typing-$roomId');
    channel
        .onBroadcast(
          event: 'typing',
          callback: (payload) {
            final id = payload['id'];
            final out = _typers[roomId];
            if (id is String && out != null && !out.isClosed) out.add(id);
          },
        )
        .subscribe();
    _channels.add(channel);
    return channel;
  }();
  @override
  Stream<String> typingIn(String roomId) {
    final out = _typers[roomId] ??= StreamController<String>.broadcast(
      onCancel: () async {
        _typers.remove(roomId)?.close();
        final channel = _typing.remove(roomId);
        if (channel != null) {
          _channels.remove(channel);
          await client.removeChannel(channel);
        }
      },
    );
    _typingChannel(roomId);
    return out.stream;
  }

  @override
  Future<void> announceTyping(String roomId) async {
    final id = currentUserId;
    if (id == null) return;
    await _typingChannel(
      roomId,
    ).sendBroadcastMessage(event: 'typing', payload: {'id': id});
  }

  @override
  Future<void> reportMessage(String roomId, String messageId) async =>
      await client.rpc(
        'jury_report',
        params: {'p_room': roomId, 'p_message': messageId},
      );
  @override
  Future<List<RankingEntry>> rankings() async {
    final rows = await client.rpc('jury_rankings') as List;
    return rows
        .map((r) => RankingEntry(r['name'], r['points'], r['cases']))
        .toList();
  }

  @override
  Stream<void> watchRoom(String id) {
    late StreamController<void> stream;
    RealtimeChannel? channel;
    stream = StreamController<void>(
      onListen: () {
        channel = client
            .channel('jury-room-$id-${DateTime.now().microsecondsSinceEpoch}')
            .onPostgresChanges(
              event: PostgresChangeEvent.update,
              schema: 'public',
              table: 'rooms',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'id',
                value: id,
              ),
              callback: (_) {
                if (!stream.isClosed) stream.add(null);
              },
            )
            .subscribe((status, error) {
              if (error != null && !stream.isClosed) stream.addError(error);
            });
        _channels.add(channel!);
      },
      onCancel: () async {
        if (channel != null) {
          _channels.remove(channel);
          await client.removeChannel(channel!);
        }
      },
    );
    return stream.stream;
  }

  @override
  Future<SoloResult> submitSolo(
    String caseKey,
    Decision decision, {
    String reason = '',
    int reviewed = 0,
    int? guess,
    Map<String, dynamic>? game,
  }) async {
    final params = {
      'p_case': caseKey,
      'p_choice': decision.name,
      'p_reason': reason,
      'p_reviewed': reviewed,
    };
    final r = Map<String, dynamic>.from(
      await _withFallback(
        () => client.rpc(
          'jury_solo_verdict',
          params: {...params, 'p_guess': ?guess, 'p_game': ?game},
        ),
        // A server without the guess update still takes the verdict.
        () => client.rpc('jury_solo_verdict', params: params),
      ),
    );
    return SoloResult(
      split: CaseSplit.fromJson(r),
      points: (r['points'] as num).toInt(),
      vote: Decision.values.byName(r['vote']),
      alreadyGiven: r['already'] == true,
      guess: r['guess'] is Map
          ? GuessResult.fromJson(Map<String, dynamic>.from(r['guess']))
          : null,
    );
  }

  /// Runs [call], and [legacy] instead when the server does not have the
  /// newer signature yet (PostgREST reports an unknown function as PGRST202).
  Future<dynamic> _withFallback(
    Future<dynamic> Function() call,
    Future<dynamic> Function() legacy,
  ) async {
    try {
      return await call();
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202') return legacy();
      rethrow;
    }
  }

  @override
  Future<SoloResult> revisitSolo(
    String caseKey,
    Decision decision, {
    required String reason,
    int reviewed = 0,
    Map<String, dynamic>? game,
  }) async {
    final r = Map<String, dynamic>.from(
      await client.rpc(
        'jury_revisit_verdict',
        params: {
          'p_case': caseKey,
          'p_choice': decision.name,
          'p_reason': reason,
          'p_reviewed': reviewed,
          'p_game': ?game,
        },
      ),
    );
    return SoloResult(
      split: CaseSplit.fromJson(r),
      points: (r['points'] as num).toInt(),
      vote: Decision.values.byName(r['vote']),
      revisited: true,
    );
  }

  @override
  Future<String> createChallenge(String caseKey) async =>
      await client.rpc('jury_create_challenge', params: {'p_case': caseKey})
          as String;

  @override
  Future<FriendChallenge?> challenge(String code) async {
    final r = await client.rpc('jury_challenge', params: {'p_code': code});
    return r is Map
        ? FriendChallenge.fromJson(Map<String, dynamic>.from(r))
        : null;
  }

  @override
  Future<FriendChallenge> answerChallenge(String code) async =>
      FriendChallenge.fromJson(
        Map<String, dynamic>.from(
          await client.rpc('jury_answer_challenge', params: {'p_code': code}),
        ),
      );

  @override
  Future<CaseSplit> caseSplit(String caseKey) async => CaseSplit.fromJson(
    Map<String, dynamic>.from(
      await client.rpc('jury_case_split', params: {'p_case': caseKey}),
    ),
  );
  @override
  Future<MiniCase> todayMini() async {
    final row = await client.rpc('jury_today_mini');
    return row == null
        ? miniForDay(indiaToday())
        : MiniCase.fromJson(Map<String, dynamic>.from(row));
  }

  @override
  Future<List<League>> leagues() async =>
      ((await client.rpc('jury_my_leagues')) as List)
          .map((e) => League.fromJson(Map<String, dynamic>.from(e)))
          .toList();
  @override
  Future<String> createLeague(String name) async =>
      await client.rpc('jury_create_league', params: {'p_name': name})
          as String;
  @override
  Future<void> joinLeague(String code) async =>
      await client.rpc('jury_join_league', params: {'p_code': code});
  @override
  Future<void> leaveLeague(String id) async =>
      await client.rpc('jury_leave_league', params: {'p_league': id});

  @override
  Future<void> signOut() => client.auth.signOut();
  @override
  Future<void> deleteAccount() async {
    await client.rpc('jury_delete_my_account');
    // The session's user no longer exists; drop it locally only.
    await client.auth.signOut(scope: SignOutScope.local);
  }

  @override
  void dispose() {
    for (final channel in List<RealtimeChannel>.of(_channels)) {
      client.removeChannel(channel);
    }
    _channels.clear();
  }
}
