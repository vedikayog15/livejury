import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:live_jury_room/core/data/demo_repository.dart';
import 'package:live_jury_room/core/models/models.dart';
import 'package:live_jury_room/core/state/jury_controller.dart';

class UnavailableRepository extends DemoRepository {
  UnavailableRepository() : super(latency: Duration.zero);
  bool fail = true;
  @override
  Future<JuryRound> openRoom(
    String caseId, {
    bool private = false,
    String? code,
  }) async {
    if (fail) throw const JuryException('Connection interrupted. Try again.');
    return super.openRoom(caseId, private: private, code: code);
  }
}

/// A cloud account whose email is not confirmed until [confirm] is called,
/// standing in for the link the user taps in their inbox.
class UnconfirmedCloudRepository extends DemoRepository {
  UnconfirmedCloudRepository() : super(latency: Duration.zero);
  final _signedIn = StreamController<void>.broadcast();
  final resent = <String>[];
  bool confirmed = false;
  @override
  bool get isDemo => false;
  @override
  Stream<void> get signedInEvents => _signedIn.stream;
  @override
  String? get currentUserId => confirmed ? 'juror-1' : null;
  @override
  Future<PlayerData> signIn({
    String? email,
    String? password,
    String? name,
    bool create = false,
  }) async {
    if (!confirmed) throw EmailConfirmationPending(email!);
    return super.signIn();
  }

  @override
  Future<PlayerData> loadPlayer() => super.signIn();
  @override
  Future<void> resendConfirmation(String email) async => resent.add(email);
  void confirm() {
    confirmed = true;
    _signedIn.add(null);
  }
}

void main() {
  test(
    'an unconfirmed account is guided, can resend, and signs in from the link',
    () async {
      final cloud = UnconfirmedCloudRepository();
      final s = JuryController(
        demoRepository: DemoRepository(latency: Duration.zero),
        cloudRepository: cloud,
      );
      expect(
        await s.signIn(
          email: 'juror@example.com',
          password: 'password123',
          name: 'Juror',
          create: true,
        ),
        isFalse,
      );
      expect(s.error, isNull, reason: 'a pending confirmation is not an error');
      expect(s.confirmationEmail, 'juror@example.com');
      expect(await s.resendConfirmation(), isTrue);
      expect(cloud.resent, ['juror@example.com']);
      cloud.confirm();
      await pumpEventQueue();
      expect(s.signedIn, isTrue);
      expect(s.confirmationEmail, isNull);
      s.dispose();
    },
  );
  test('a failed room action preserves state and is retryable', () async {
    final repo = UnavailableRepository();
    final s = JuryController(
      demoRepository: repo,
      simulationInterval: const Duration(days: 1),
    );
    await s.signIn(demo: true);
    expect(await s.openRoom(s.cases.first), isFalse);
    expect(s.error, contains('Try again'));
    expect(s.room, isNull);
    expect(s.busy, isFalse);
    repo.fail = false;
    expect(await s.openRoom(s.cases.first), isTrue);
    expect(s.error, isNull);
    expect(s.resumeRoute, '/room');
    s.dispose();
  });
  test(
    'missing cloud configuration does not fabricate a signed-in account',
    () async {
      final s = JuryController(
        demoRepository: DemoRepository(latency: Duration.zero),
      );
      expect(
        await s.signIn(email: 'juror@example.com', password: 'password123'),
        isFalse,
      );
      expect(s.signedIn, isFalse);
      expect(s.error, contains('Accounts are unavailable'));
      expect(await s.signIn(demo: true), isTrue);
      expect(s.isDemo, isTrue);
      s.dispose();
    },
  );
  test('concurrent taps cannot start duplicate operations', () async {
    final s = JuryController(
      demoRepository: DemoRepository(latency: const Duration(milliseconds: 20)),
    );
    final first = s.signIn(demo: true);
    expect(s.busy, isTrue);
    expect(await s.signIn(demo: true), isFalse);
    expect(await first, isTrue);
    expect(s.busy, isFalse);
    s.dispose();
  });
}
