import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:live_jury_room/app/jury_app.dart';
import 'package:live_jury_room/core/data/demo_repository.dart';
import 'package:live_jury_room/core/models/models.dart';
import 'package:live_jury_room/core/state/jury_controller.dart';

/// Behaves like Supabase email auth with codes: new accounts must confirm a
/// code before they get a session, and a reset code opens a recovery session.
class FakeEmailAuth extends DemoRepository {
  FakeEmailAuth() : super(latency: Duration.zero);
  static const signupCode = '123456', resetCode = '654321';
  final accounts = <String, ({String password, bool confirmed})>{};
  final sent = <String>[];
  String? session;

  @override
  bool get isDemo => false;
  @override
  String? get currentUserId => session;

  @override
  Future<PlayerData> signIn({
    String? email,
    String? password,
    String? name,
    bool create = false,
  }) async {
    final account = accounts[email];
    if (create) {
      if (account != null && account.confirmed) {
        throw const JuryException(
          'An account with this email already exists. Sign in instead, or use Forgot password?',
        );
      }
      accounts[email!] = (password: password!, confirmed: false);
      sent.add('signup:$email');
      throw EmailConfirmationPending(email);
    }
    if (account == null || account.password != password) {
      throw const JuryException('Invalid login credentials');
    }
    if (!account.confirmed) {
      sent.add('signup:$email');
      throw EmailConfirmationPending(email!);
    }
    session = email;
    return super.signIn();
  }

  @override
  Future<PlayerData> loadPlayer() => super.signIn();
  @override
  Future<void> resendConfirmation(String email) async =>
      sent.add('signup:$email');
  @override
  Future<void> verifySignupCode(String email, String code) async {
    if (code != signupCode) {
      throw const JuryException('That code is wrong or has expired.');
    }
    final a = accounts[email]!;
    accounts[email] = (password: a.password, confirmed: true);
    session = email;
  }

  @override
  Future<void> resetPassword(String email) async => sent.add('reset:$email');
  @override
  Future<void> verifyRecoveryCode(String email, String code) async {
    if (code != resetCode) {
      throw const JuryException('That code is wrong or has expired.');
    }
    session = email;
  }

  @override
  Future<void> updatePassword(String password) async {
    final a = accounts[session]!;
    accounts[session!] = (password: password, confirmed: a.confirmed);
  }

  @override
  Future<void> signOut() async => session = null;
}

void main() {
  late FakeEmailAuth auth;
  late JuryController state;

  Future<void> openSignIn(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    auth = FakeEmailAuth();
    state = JuryController(
      demoRepository: DemoRepository(latency: Duration.zero),
      cloudRepository: auth,
    );
    addTearDown(state.dispose);
    await tester.pumpWidget(JuryApp(controller: state));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Take your seat'));
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String label, String text) async {
    final field = find.widgetWithText(TextFormField, label);
    await tester.ensureVisible(field);
    await tester.enterText(field, text);
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    final target = find.text(text).last;
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets('sign up: the code step appears, rejects a wrong code, then '
      'confirms and enters the lobby', (tester) async {
    await openSignIn(tester);
    await tapText(tester, 'Create account');
    await type(tester, 'Display name', 'Juror One');
    await type(tester, 'Email address', 'one@example.com');
    await type(tester, 'Password', 'password123');
    await tapText(tester, 'Create your account');

    expect(find.text('Confirm your email'), findsOneWidget);
    expect(find.textContaining('one@example.com'), findsWidgets);
    expect(auth.sent, ['signup:one@example.com']);

    await type(tester, 'Code', '000000');
    await tapText(tester, 'Confirm and enter');
    expect(find.textContaining('wrong or has expired'), findsOneWidget);
    expect(state.signedIn, isFalse);

    await tapText(tester, 'Send a new code');
    expect(auth.sent.length, 2);

    await type(tester, 'Code', FakeEmailAuth.signupCode);
    await tapText(tester, 'Confirm and enter');
    expect(state.signedIn, isTrue);
    expect(find.text('Find my jury'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sign in before confirming sends a code and asks for it', (
    tester,
  ) async {
    await openSignIn(tester);
    auth.accounts['two@example.com'] = (
      password: 'password123',
      confirmed: false,
    );
    await type(tester, 'Email address', 'two@example.com');
    await type(tester, 'Password', 'password123');
    await tapText(tester, 'Sign in');
    expect(find.text('Confirm your email'), findsOneWidget);
    expect(auth.sent, ['signup:two@example.com']);
    await type(tester, 'Code', FakeEmailAuth.signupCode);
    await tapText(tester, 'Confirm and enter');
    expect(state.signedIn, isTrue);
  });

  testWidgets('sign in with a confirmed account goes straight in, and a wrong '
      'password explains itself', (tester) async {
    await openSignIn(tester);
    auth.accounts['three@example.com'] = (
      password: 'password123',
      confirmed: true,
    );
    await type(tester, 'Email address', 'three@example.com');
    await type(tester, 'Password', 'wrong-password');
    await tapText(tester, 'Sign in');
    expect(find.text('Invalid login credentials'), findsOneWidget);
    await type(tester, 'Password', 'password123');
    await tapText(tester, 'Sign in');
    expect(state.signedIn, isTrue);
    expect(find.text('Find my jury'), findsOneWidget);
  });

  testWidgets('signing up again with an existing account says so', (
    tester,
  ) async {
    await openSignIn(tester);
    auth.accounts['four@example.com'] = (
      password: 'password123',
      confirmed: true,
    );
    await tapText(tester, 'Create account');
    await type(tester, 'Display name', 'Juror Four');
    await type(tester, 'Email address', 'four@example.com');
    await type(tester, 'Password', 'password123');
    await tapText(tester, 'Create your account');
    expect(find.textContaining('already exists'), findsOneWidget);
    expect(find.text('Confirm your email'), findsNothing);
  });

  testWidgets('forgot password: code, new password, then sign in with it', (
    tester,
  ) async {
    await openSignIn(tester);
    auth.accounts['five@example.com'] = (
      password: 'old-password',
      confirmed: true,
    );
    await tapText(tester, 'Forgot password?');
    expect(find.text('Enter your email address first.'), findsOneWidget);

    await type(tester, 'Email address', 'five@example.com');
    await tapText(tester, 'Forgot password?');
    expect(find.text('Reset your password'), findsOneWidget);
    expect(auth.sent, ['reset:five@example.com']);

    await type(tester, 'Code', '111111');
    await tapText(tester, 'Continue');
    expect(find.textContaining('wrong or has expired'), findsOneWidget);

    await type(tester, 'Code', FakeEmailAuth.resetCode);
    await tapText(tester, 'Continue');
    expect(find.text('Save new password'), findsOneWidget);

    await type(tester, 'New password', 'new-password-1');
    await tapText(tester, 'Save new password');
    expect(auth.accounts['five@example.com']!.password, 'new-password-1');
    expect(state.signedIn, isFalse);
    expect(find.text('Forgot password?'), findsOneWidget);

    await type(tester, 'Email address', 'five@example.com');
    await type(tester, 'Password', 'new-password-1');
    await tapText(tester, 'Sign in');
    expect(state.signedIn, isTrue);
  });

  testWidgets('a code step can be abandoned for a different email', (
    tester,
  ) async {
    await openSignIn(tester);
    await type(tester, 'Email address', 'six@example.com');
    await tapText(tester, 'Forgot password?');
    expect(find.text('Reset your password'), findsOneWidget);
    await tapText(tester, 'Use a different email');
    expect(find.text('Forgot password?'), findsOneWidget);
    expect(state.recoveryEmail, isNull);
  });
}
