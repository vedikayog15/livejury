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
  @override
  Future<void> verifySignupCode(String email, String code) async {
    if (code != '123456') {
      throw const JuryException('That code is wrong or has expired.');
    }
    confirmed = true;
  }

  String? resetFor;
  @override
  Future<void> resetPassword(String email) async => resetFor = email;
  @override
  Future<void> verifyRecoveryCode(String email, String code) async {
    if (code != '654321') {
      throw const JuryException('That code is wrong or has expired.');
    }
  }

  void confirm() {
    confirmed = true;
    _signedIn.add(null);
  }
}

/// Stands in for the reset link arriving: a recovery session, or an error
/// when the link has expired.
class RecoveryLinkRepository extends DemoRepository {
  RecoveryLinkRepository() : super(latency: Duration.zero);
  final links = StreamController<void>.broadcast();
  @override
  bool get isDemo => false;
  @override
  Stream<void> get passwordRecoveryEvents => links.stream;
}

void main() {
  test('a sign-up code confirms the account and signs straight in', () async {
    final cloud = UnconfirmedCloudRepository();
    final s = JuryController(
      demoRepository: DemoRepository(latency: Duration.zero),
      cloudRepository: cloud,
    );
    await s.signIn(
      email: 'juror@example.com',
      password: 'password123',
      name: 'Juror',
      create: true,
    );
    expect(s.confirmationEmail, 'juror@example.com');
    expect(await s.confirmEmail('000000'), isFalse);
    expect(s.error, contains('wrong or has expired'));
    expect(s.signedIn, isFalse);
    expect(await s.confirmEmail('123456'), isTrue);
    expect(s.signedIn, isTrue);
    expect(s.confirmationEmail, isNull);
    s.dispose();
  });
  test('a reset code opens the new-password step', () async {
    final cloud = UnconfirmedCloudRepository();
    final s = JuryController(
      demoRepository: DemoRepository(latency: Duration.zero),
      cloudRepository: cloud,
    );
    expect(await s.resetPassword('juror@example.com'), isTrue);
    expect(cloud.resetFor, 'juror@example.com');
    expect(s.recoveryEmail, 'juror@example.com');
    expect(await s.verifyRecoveryCode('111111'), isFalse);
    expect(s.recoveryRequired, isFalse);
    expect(await s.verifyRecoveryCode('654321'), isTrue);
    expect(s.recoveryRequired, isTrue);
    expect(s.recoveryEmail, isNull);
    s.dispose();
  });
  test(
    'a reset link opens the new-password step; a dead link explains itself',
    () async {
      final cloud = RecoveryLinkRepository();
      final s = JuryController(
        demoRepository: DemoRepository(latency: Duration.zero),
        cloudRepository: cloud,
      );
      cloud.links.addError(Exception('otp_expired'));
      await pumpEventQueue();
      expect(s.recoveryRequired, isFalse);
      expect(s.error, contains('expired or was already used'));
      cloud.links.add(null);
      await pumpEventQueue();
      expect(s.recoveryRequired, isTrue);
      expect(s.error, isNull);
      s.dispose();
    },
  );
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
