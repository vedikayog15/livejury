import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:live_jury_room/app/jury_app.dart';
import 'package:live_jury_room/core/data/demo_repository.dart';
import 'package:live_jury_room/core/data/mini_cases.dart';
import 'package:live_jury_room/core/models/models.dart';
import 'package:live_jury_room/core/models/progress.dart';
import 'package:live_jury_room/core/state/jury_controller.dart';
import 'package:live_jury_room/core/data/demo_cases.dart';
import 'package:live_jury_room/design/widgets/chamber_art.dart';

CaseRecord _record(
  DateTime date, {
  String mode = 'solo',
  Decision? vote = Decision.notResponsible,
  bool minority = false,
  int points = 40,
  int citations = 0,
  bool changedMind = false,
}) => CaseRecord(
  roomId: 'r',
  caseId: 'c${date.millisecondsSinceEpoch}',
  title: 'Case',
  outcome: 'Solo verdict',
  reason: 'A reason long enough to count.',
  points: points,
  reviewed: 4,
  citations: citations,
  date: date,
  changedMind: changedMind,
  vote: vote,
  minority: minority,
  mode: mode,
);

void main() {
  group('progress rules', () {
    test('tiers follow points and show progress to the next', () {
      expect(tierFor(0).name, 'Newcomer');
      expect(tierFor(100).name, 'Juror');
      expect(tierFor(3200).name, 'Grand Arbiter');
      expect(nextTier(120)!.name, 'Seasoned Juror');
      expect(tierProgress(200), closeTo(.5, .001));
      expect(nextTier(5000), isNull);
    });

    test('a streak counts India days and survives until the day ends', () {
      // 18:00 UTC is 23:30 in India, so each instant lands on its own day.
      final now = DateTime.utc(2026, 11, 27, 6);
      DateTime day(int d) => DateTime.utc(2026, 11, d, 6);
      final history = [_record(day(24)), _record(day(25)), _record(day(26))];
      final s = streakFor(history, now);
      expect(s.current, 3, reason: 'yesterday still counts before today ends');
      expect(s.playedToday, isFalse);
      final withToday = streakFor([...history, _record(day(27))], now);
      expect(withToday.current, 4);
      expect(withToday.longest, 4);
      final broken = streakFor([_record(day(20)), _record(day(26))], now);
      expect(broken.current, 1);
    });

    test('badges, personality and the share line', () {
      final now = DateTime.utc(2026, 11, 27, 6);
      final history = [
        for (var d = 21; d <= 27; d++)
          _record(DateTime.utc(2026, 11, d, 6), minority: d.isEven),
      ];
      final p = PlayerData(id: 'p', name: 'Juror', history: history);
      final earned = {
        for (final b in badgesFor(p, now))
          if (b.earned) b.name,
      };
      expect(
        earned,
        containsAll(['Week on the bench', 'Lone voice', 'Solo sleuth']),
      );
      expect(earned, isNot(contains('Month of verdicts')));
      expect(personalityFor(history)!.name, 'The Lone Voice');
      expect(personalityFor(history.take(2).toList()), isNull);
      expect(
        personalityFor([
          for (var i = 0; i < 4; i++)
            _record(DateTime.utc(2026, 11, 20 + i), minority: false),
        ])!.name,
        'The Skeptic',
      );
      final text = shareText(
        title: 'The Glass Hour',
        vote: Decision.notResponsible,
        split: const CaseSplit(responsible: 30, notResponsible: 70),
        category: 'Criminal',
        streak: 4,
      );
      expect(text, contains('Not guilty'));
      expect(text, contains('70% agreed'));
      expect(text, contains('4-day streak'));
      expect(text, isNot(contains('lone voice')));
    });

    test('everyone gets the same mini each day, in order', () {
      final a = miniForDay(DateTime.utc(2026, 1, 1));
      final b = miniForDay(DateTime.utc(2026, 1, 2));
      expect(a.id, 'm01');
      expect(b.id, 'm02');
      expect(miniForDay(DateTime.utc(2026, 1, 22)).id, 'm01');
    });
  });

  group('weekly case artwork', () {
    test('only an https illustration is accepted', () {
      final base = demoCases.first.toJson();
      expect(
        CaseFile.fromJson({
          ...base,
          'art_url': 'https://cdn.test/a.png',
        }).artUrl,
        'https://cdn.test/a.png',
      );
      expect(
        CaseFile.fromJson({...base, 'art_url': 'javascript:x'}).artUrl,
        isNull,
      );
      expect(CaseFile.fromJson(base).artUrl, isNull);
    });

    testWidgets('the drawing shows until there is an illustration', (
      tester,
    ) async {
      final drawnOnly = demoCases.first;
      await tester.pumpWidget(
        MaterialApp(home: CaseArtwork(file: drawnOnly, height: 120)),
      );
      expect(find.byType(DossierArt), findsOneWidget);
      expect(find.byType(Image), findsNothing);

      final illustrated = CaseFile.fromJson({
        ...drawnOnly.toJson(),
        'art_url': 'https://cdn.test/a.png',
        'art_alt': 'A gallery at night',
      });
      await tester.pumpWidget(
        MaterialApp(home: CaseArtwork(file: illustrated, height: 120)),
      );
      // The drawing stays underneath while the image loads or if it fails.
      expect(find.byType(DossierArt), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
      expect(find.bySemanticsLabel('A gallery at night'), findsOneWidget);
    });
  });

  group('screens', () {
    late JuryController state;
    setUp(() {
      state = JuryController(
        demoRepository: DemoRepository(latency: Duration.zero),
        simulationInterval: const Duration(days: 1),
      );
    });
    tearDown(() => state.dispose());

    Future<void> launch(WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(JuryApp(controller: state));
      await tester.pumpAndSettle();
      final signedIn = state.signIn(demo: true);
      await tester.pumpAndSettle();
      expect(await signedIn, isTrue);
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .pushNamedAndRemoveUntil('/home', (_) => false);
      await tester.pumpAndSettle();
    }

    Future<void> tapText(WidgetTester tester, String text) async {
      final f = find.text(text).last;
      await tester.ensureVisible(f);
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    testWidgets('solo: read, decide, explain, reveal, and points', (
      tester,
    ) async {
      await launch(tester);
      await tapText(tester, 'Decide alone');
      expect(find.text('Seal my verdict'), findsOneWidget);
      // Open two exhibits for reading points.
      for (final title in [
        state.cases.first.evidence[0].title,
        state.cases.first.evidence[1].title,
      ]) {
        await tapText(tester, title);
      }
      await tapText(tester, 'Not guilty');
      await tester.enterText(
        find.byType(TextField).last,
        'The access log names a key, not the person holding it.',
      );
      await tester.pump();
      await tapText(tester, 'Seal my verdict');
      expect(find.text('You said'.toUpperCase()), findsOneWidget);
      expect(find.text('+30 points'), findsOneWidget);
      expect(find.text('Share your verdict'), findsOneWidget);
      expect(state.player!.history.first.mode, 'solo');
      expect(state.streak.current, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('daily mini from the lobby, then the streak calendar', (
      tester,
    ) async {
      await launch(tester);
      await tester.ensureVisible(find.byKey(const Key('daily-mini')));
      await tester.tap(find.byKey(const Key('daily-mini')));
      await tester.pumpAndSettle();
      expect(find.text(state.mini.title), findsOneWidget);
      await tapText(
        tester,
        verdictLabelFor(state.mini.category, Decision.responsible),
      );
      expect(find.text('+15 points'), findsOneWidget);
      expect(state.soloRecordFor(state.mini.key), isNotNull);
      tester.state<NavigatorState>(find.byType(Navigator)).pushNamed('/streak');
      await tester.pumpAndSettle();
      expect(find.text('Best streak'), findsOneWidget);
      expect(find.textContaining('Today is in'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a league can be created on the rankings', (tester) async {
      await launch(tester);
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .pushNamed('/leaderboard');
      await tester.pumpAndSettle();
      await tapText(tester, 'Leagues');
      expect(find.text('Better with friends.'), findsOneWidget);
      await tapText(tester, 'Create');
      await tester.enterText(find.byType(TextField).last, 'Friday Jurors');
      await tapText(tester, 'Continue');
      expect(find.text('Friday Jurors'), findsOneWidget);
      expect(find.textContaining('(you)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

String verdictLabelFor(String category, Decision d) => category == 'Civil'
    ? (d == Decision.responsible ? 'Liable' : 'Not liable')
    : (d == Decision.responsible ? 'Guilty' : 'Not guilty');
