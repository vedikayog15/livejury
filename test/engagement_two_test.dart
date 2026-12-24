import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:live_jury_room/app/jury_app.dart';
import 'package:live_jury_room/core/conversation/room_talk.dart';
import 'package:live_jury_room/core/data/case_plays.dart';
import 'package:live_jury_room/core/data/demo_cases.dart';
import 'package:live_jury_room/core/data/demo_repository.dart';
import 'package:live_jury_room/core/models/models.dart';
import 'package:live_jury_room/core/models/progress.dart';
import 'package:live_jury_room/core/state/jury_controller.dart';
import 'package:live_jury_room/features/solo/solo_screens.dart';

/// Noon in India on [d] November 2026.
DateTime _nov(int d) => DateTime.utc(2026, 11, d, 6, 30);

CaseRecord _played(DateTime date, {String caseId = '', Revisit? revisit}) =>
    CaseRecord(
      roomId: 'solo:$caseId',
      caseId: caseId.isEmpty ? 'c${date.millisecondsSinceEpoch}' : caseId,
      title: 'Case',
      outcome: 'Solo verdict',
      reason: 'A reason long enough to count.',
      points: 40,
      reviewed: 3,
      citations: 0,
      date: date,
      changedMind: false,
      vote: Decision.responsible,
      mode: 'daily',
      revisit: revisit,
    );

/// A weekly case released on [release] (an India day) whose last exhibit
/// arrives three days later.
CaseFile _weekly(DateTime release) {
  final base = demoCases.first.toJson();
  final evidence = base['evidence'] as List;
  return CaseFile.fromJson({
    ...base,
    'id': 'weekly-late',
    'title': 'The Late Exhibit',
    'daily_release_date':
        '${release.year}-${'${release.month}'.padLeft(2, '0')}-${'${release.day}'.padLeft(2, '0')}',
    'drops': {(evidence.last as Map)['id']: 3},
    'holdout': holdoutFor(demoCases.first)!.toJson(),
    'script': scriptFor(demoCases.first).toJson(),
  });
}

/// Stands in for an account: challenges go through, and the sender's verdict
/// is revealed only once the player has given theirs.
class _ChallengeRepository extends DemoRepository {
  _ChallengeRepository() : super(latency: Duration.zero);
  final answered = <String>[];
  @override
  bool get isDemo => false;
  @override
  Future<PlayerData> loadPlayer() => super.signIn();
  @override
  Future<String> createChallenge(String caseKey) async => 'ABCD2345';
  @override
  Future<FriendChallenge?> challenge(String code) async {
    final mine = (await loadPlayer()).history
        .where((r) => r.caseId == demoCases.first.id && !r.isRoom)
        .firstOrNull
        ?.vote;
    return FriendChallenge.fromJson({
      'code': code,
      'case_id': demoCases.first.id,
      'title': demoCases.first.title,
      'category': demoCases.first.category,
      'from': 'Asha',
      'my_vote': mine?.name,
      'their_vote': mine == null ? null : 'responsible',
    });
  }

  @override
  Future<FriendChallenge> answerChallenge(String code) async {
    answered.add(code);
    return (await challenge(code))!;
  }
}

void main() {
  group('streak freezes', () {
    test('seven days in a row earn a freeze that covers a missed day', () {
      final history = [
        for (var d = 1; d <= 7; d++) _played(_nov(d)),
        // The 8th is missed.
        _played(_nov(9)),
      ];
      final s = streakFor(history, _nov(9));
      expect(s.current, 8, reason: 'the frozen day keeps the run going');
      expect(s.frozen, {DateTime.utc(2026, 11, 8)});
      expect(s.freezes, 0, reason: 'the freeze was spent');
      expect(s.longest, 8);
    });

    test('a streak survives an unplayed today and a frozen yesterday', () {
      final history = [for (var d = 1; d <= 7; d++) _played(_nov(d))];
      final s = streakFor(history, _nov(9));
      expect(s.current, 7);
      expect(s.playedToday, isFalse);
      expect(s.frozen, contains(DateTime.utc(2026, 11, 8)));
    });

    test('two missed days need two freezes; one is not enough', () {
      final history = [
        for (var d = 1; d <= 7; d++) _played(_nov(d)),
        _played(_nov(10)),
      ];
      final s = streakFor(history, _nov(10));
      expect(s.current, 1);
      expect(s.longest, 7);
    });

    test('freezes cap at two, and the next one is counted down', () {
      final history = [for (var d = 1; d <= 25; d++) _played(_nov(d))];
      final s = streakFor(history, _nov(25));
      expect(s.freezes, maxFreezes);
      expect(s.toNextFreeze, isNull);
      final early = streakFor(history.take(3).toList(), _nov(3));
      expect(early.freezes, 0);
      expect(early.toNextFreeze, 4);
    });

    test('a second look at a verdict counts as a day played', () {
      final history = [
        _played(
          _nov(1),
          revisit: Revisit(first: Decision.responsible, date: _nov(2)),
        ),
        _played(_nov(3)),
      ];
      expect(streakFor(history, _nov(3)).current, 3);
    });
  });

  group('late evidence', () {
    final release = DateTime.utc(2026, 11, 23);
    final file = _weekly(release);
    final late = file.evidence.last;

    test('the last exhibit is held back until day three', () {
      expect(file.completeOn, DateTime.utc(2026, 11, 26));
      expect(file.isOpen(late, DateTime.utc(2026, 11, 25)), isFalse);
      expect(file.openEvidence(DateTime.utc(2026, 11, 25)), hasLength(3));
      expect(file.isComplete(DateTime.utc(2026, 11, 26)), isTrue);
      // The schedule survives a round trip, and library cases have none.
      expect(CaseFile.fromJson(file.toJson()).drops, {late.id: 3});
      expect(demoCases.first.completeOn, isNull);
      expect(demoCases.first.isComplete(DateTime.utc(2026, 1, 1)), isTrue);
    });

    test('an early verdict can be revisited once, within the week', () {
      final early = _played(_nov(24), caseId: file.id);
      expect(canRevisit(early, file, _nov(25)), isFalse, reason: 'not yet');
      expect(canRevisit(early, file, _nov(26)), isTrue);
      expect(canRevisit(early, file, _nov(29)), isTrue, reason: 'day six');
      expect(canRevisit(early, file, _nov(30)), isFalse, reason: 'week over');
      final full = _played(_nov(26), caseId: file.id);
      expect(canRevisit(full, file, _nov(27)), isFalse, reason: 'had it all');
      final again = _played(
        _nov(24),
        caseId: file.id,
        revisit: Revisit(first: Decision.responsible, date: _nov(26)),
      );
      expect(canRevisit(again, file, _nov(27)), isFalse, reason: 'once only');
    });
  });

  group('persuasion in a demo room', () {
    test(
      'turning a juror with your arguments is credited at the verdict',
      () async {
        final repo = DemoRepository(latency: Duration.zero);
        addTearDown(repo.dispose);
        await repo.signIn();
        final c = demoCases.first;
        final r = await repo.openRoom(c.id);
        for (var i = 0; i < 5; i++) {
          await repo.addSimulatedJuror(r.id);
        }
        await repo.startRoom(r.id);
        for (final e in c.evidence) {
          await repo.review(r.id, e.id);
        }
        const stance = Decision.notResponsible;
        await repo.vote(r.id, stance);
        final favoured = [
          for (final e in scriptFor(c).favors.entries)
            if (e.value == stance) e.key,
        ];
        final cites = favoured.isEmpty
            ? [for (final e in c.evidence) e.id]
            : favoured;
        for (var i = 0; i < 12 && RoomTalk(c, r).won.isEmpty; i++) {
          await repo.sendMessage(
            r.id,
            'Look closely at this exhibit: it leaves real doubt about who was '
            'there, and nothing else in the file closes that gap for me.',
            cites[i % cites.length],
          );
          final mine = r.messages.lastWhere((m) => m.senderId == 'demo-you');
          for (final beat in RoomTalk(c, r).respond(mine, stance)) {
            await repo.postSimMessage(r.id, beat);
          }
          // The room's one-message-at-a-time pacing is the controller's job.
          await Future<void>.delayed(const Duration(milliseconds: 2));
        }
        expect(
          RoomTalk(c, r).won,
          isNotEmpty,
          reason: 'evidence moves a juror',
        );
        await repo.beginFinalVote(r.id);
        await repo.vote(
          r.id,
          stance,
          finalVote: true,
          reason: 'The evidence never closes the gap in the timeline.',
        );
        final record = (await repo.loadPlayer()).history.first;
        expect(record.swayed, greaterThanOrEqualTo(1));
        expect(record.nods, greaterThanOrEqualTo(1));
        expect(
          record.points,
          60 +
              c.evidence.length * 10 +
              20 +
              record.swayed.clamp(0, 3) * 15 +
              record.nods.clamp(0, 5) * 2,
        );
        expect(
          badgesFor(
            await repo.loadPlayer(),
          ).firstWhere((b) => b.name == 'Swayed the room').earned,
          isTrue,
        );
      },
    );
  });

  group('screens', () {
    late JuryController state;
    late DemoRepository repo;

    Future<void> launch(WidgetTester tester, JuryController controller) async {
      state = controller;
      tester.view.physicalSize = const Size(390, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(JuryApp(controller: state));
      await tester.pumpAndSettle();
    }

    /// Demo calls wait on simulated time, so pump while they finish.
    Future<T> settle<T>(WidgetTester tester, Future<T> call) async {
      await tester.pumpAndSettle();
      return call;
    }

    Future<void> tapText(WidgetTester tester, String text) async {
      final f = find.text(text).last;
      await tester.ensureVisible(f);
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    testWidgets('late evidence: an early verdict, then a second look', (
      tester,
    ) async {
      final today = indiaToday();
      // Released two days ago: the last exhibit arrives tomorrow.
      final file = _weekly(today.subtract(const Duration(days: 2)));
      repo = DemoRepository(
        latency: Duration.zero,
        cases: [file, ...demoCases],
      );
      final controller = JuryController(
        demoRepository: repo,
        simulationInterval: const Duration(days: 1),
        talkPace: Duration.zero,
      );
      addTearDown(controller.dispose);
      await launch(tester, controller);
      expect(await settle(tester, state.signIn(demo: true)), isTrue);
      final nav = tester.state<NavigatorState>(find.byType(Navigator));
      nav.pushNamed('/solo', arguments: file);
      await tester.pumpAndSettle();
      // While the file is incomplete it is the classic form, not the Holdout.
      expect(find.text('Face the room'), findsNothing);
      expect(
        find.textContaining('Late evidence · arrives tomorrow'),
        findsOneWidget,
      );
      expect(
        find.textContaining('One more exhibit arrives tomorrow'),
        findsOneWidget,
      );
      expect(find.textContaining('of 3 opened'), findsOneWidget);
      await tapText(tester, file.label(Decision.responsible));
      await tester.enterText(
        find.byType(TextField).first,
        'Three exhibits put the manager at the door.',
      );
      await tester.pump();
      await tapText(tester, 'Seal my verdict');
      expect(
        find.textContaining('Late evidence arrives tomorrow'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('revisit')), findsNothing);

      // Two days later the file is complete: the verdict can be revisited.
      final record = state.player!.history.first;
      state.player!.history[0] = CaseRecord.fromJson({
        ...record.toJson(),
        'date': record.date.subtract(const Duration(days: 2)).toIso8601String(),
      });
      final later = _weekly(today.subtract(const Duration(days: 4)));
      state.cases = [later, ...demoCases];
      repo.cases
        ..clear()
        ..addAll([later, ...demoCases]);
      nav.pushNamedAndRemoveUntil('/home', (_) => false);
      await tester.pumpAndSettle();
      expect(find.text('New evidence is in'), findsOneWidget);
      nav.pushNamed(
        '/solo-result',
        arguments: SoloResultArgs(
          caseKey: later.id,
          title: later.title,
          category: later.category,
          mode: 'daily',
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('revisit')));
      await tester.tap(find.byKey(const Key('revisit')));
      await tester.pumpAndSettle();
      expect(find.text('Second look'), findsWidgets);
      expect(
        find.text('Face the room'),
        findsOneWidget,
        reason: 'the Holdout is open',
      );
      await tapText(tester, later.label(Decision.notResponsible));
      await tester.tap(find.byKey(const Key('holdout-start')));
      await tester.pumpAndSettle();
      // Concede everything: quickest way through to the verdict.
      final holdout = holdoutFor(later)!;
      for (var i = 0; i < holdout.facing(Decision.notResponsible).length; i++) {
        final concede = find.byKey(const Key('holdout-concede'));
        if (concede.evaluate().isEmpty) break;
        await tester.ensureVisible(concede);
        await tester.tap(concede);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('holdout-next')));
        await tester.pumpAndSettle();
      }
      await tester.enterText(
        find.byType(TextField).last,
        'The last exhibit puts someone else at the door.',
      );
      await tester.pump();
      await tapText(tester, 'Seal my second look');
      expect(find.text('+10 second look'), findsOneWidget);
      expect(
        find.textContaining('Second look: you first said'),
        findsOneWidget,
      );
      final revised = state.soloRecordFor(later.id)!;
      expect(revised.vote, Decision.notResponsible);
      expect(revised.revisit!.first, Decision.responsible);
      expect(revised.changedMind, isTrue);
      expect(revised.points, record.points + 10);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the streak screen shows freezes held and days they covered', (
      tester,
    ) async {
      repo = DemoRepository(latency: Duration.zero);
      final controller = JuryController(
        demoRepository: repo,
        simulationInterval: const Duration(days: 1),
        talkPace: Duration.zero,
      );
      addTearDown(controller.dispose);
      await launch(tester, controller);
      expect(await settle(tester, state.signIn(demo: true)), isTrue);
      final today = indiaToday();
      state.player!.history = [
        for (var d = 9; d >= 2; d--)
          _played(
            today.subtract(Duration(days: d)).add(const Duration(hours: 6)),
          ),
        // Yesterday was missed.
        _played(today.add(const Duration(hours: 6))),
      ];
      final semantics = tester.ensureSemantics();
      tester.state<NavigatorState>(find.byType(Navigator)).pushNamed('/streak');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('streak-freezes')), findsOneWidget);
      expect(
        find.text('No streak freezes ready'),
        findsOneWidget,
        reason: 'spent on yesterday',
      );
      expect(find.text('Freeze used'), findsOneWidget);
      // The calendar shows this month, so yesterday is on it unless today is
      // the first.
      if (today.subtract(const Duration(days: 1)).month == today.month) {
        expect(
          find.bySemanticsLabel(RegExp('covered by a streak freeze')),
          findsOneWidget,
        );
      }
      semantics.dispose();
      expect(state.streak.current, 9);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a challenge link: sealed until answered, then side by side', (
      tester,
    ) async {
      final cloud = _ChallengeRepository();
      final controller = JuryController(
        demoRepository: DemoRepository(latency: Duration.zero),
        cloudRepository: cloud,
        simulationInterval: const Duration(days: 1),
        talkPace: Duration.zero,
      );
      addTearDown(controller.dispose);
      controller.openChallengeLink('abcd2345');
      await launch(tester, controller);
      await settle(tester, controller.loadChallenge());
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          'Asha challenged you on “${demoCases.first.title}”',
        ),
        findsOneWidget,
      );
      expect(
        await settle(
          tester,
          state.signIn(email: 'a@example.com', password: 'secret123'),
        ),
        isTrue,
      );
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .pushNamedAndRemoveUntil('/home', (_) => false);
      await tester.pumpAndSettle();
      // The lobby hands over to the challenge.
      expect(find.text('Asha wants your verdict.'), findsOneWidget);
      expect(
        find.textContaining('Asha will see your verdict too'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('take-challenge')));
      await tester.pumpAndSettle();
      expect(find.text('Face the room'), findsOneWidget);
      final file = demoCases.first;
      await tapText(tester, file.label(Decision.notResponsible));
      await tester.tap(find.byKey(const Key('holdout-start')));
      await tester.pumpAndSettle();
      for (var i = 0; i < 5; i++) {
        final concede = find.byKey(const Key('holdout-concede'));
        if (concede.evaluate().isEmpty) break;
        await tester.ensureVisible(concede);
        await tester.tap(concede);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('holdout-next')));
        await tester.pumpAndSettle();
      }
      await tester.enterText(
        find.byType(TextField).last,
        'Nobody saw a face, and the log names only a key.',
      );
      await tester.pump();
      await tapText(tester, 'Seal my verdict');
      expect(cloud.answered, ['ABCD2345']);
      expect(find.byKey(const Key('face-off')), findsOneWidget);
      expect(find.text('You and Asha see it differently.'), findsOneWidget);
      expect(find.byKey(const Key('challenge-friend')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the verdict card opens in a share sheet', (tester) async {
      repo = DemoRepository(latency: Duration.zero);
      final controller = JuryController(
        demoRepository: repo,
        simulationInterval: const Duration(days: 1),
        talkPace: Duration.zero,
      );
      addTearDown(controller.dispose);
      await launch(tester, controller);
      expect(await settle(tester, state.signIn(demo: true)), isTrue);
      expect(
        await settle(
          tester,
          state.giveSoloVerdict(state.mini.key, Decision.responsible),
        ),
        isNotNull,
      );
      tester.state<NavigatorState>(find.byType(Navigator)).pushNamed('/mini');
      await tester.pumpAndSettle();
      await tapText(tester, 'Share your verdict');
      expect(find.byKey(const Key('share-image')), findsOneWidget);
      expect(find.text('MY VERDICT'), findsOneWidget);
      expect(find.textContaining('live-jury.web.app'), findsOneWidget);
      expect(
        find.byKey(const Key('challenge-friend')),
        findsNothing,
        reason: 'demo',
      );
      expect(tester.takeException(), isNull);
    });
  });
}
