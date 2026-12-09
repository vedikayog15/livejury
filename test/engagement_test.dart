import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:live_jury_room/app/jury_app.dart';
import 'package:live_jury_room/core/data/case_plays.dart';
import 'package:live_jury_room/core/data/demo_repository.dart';
import 'package:live_jury_room/core/data/mini_cases.dart';
import 'package:live_jury_room/core/models/models.dart';
import 'package:live_jury_room/core/models/play.dart';
import 'package:live_jury_room/core/models/progress.dart';
import 'package:live_jury_room/core/state/jury_controller.dart';
import 'package:live_jury_room/core/data/demo_cases.dart';
import 'package:live_jury_room/design/case_photos.dart';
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
      expect(
        miniForDay(
          DateTime.utc(2026, 1, 1).add(Duration(days: miniCases.length)),
        ).id,
        'm01',
      );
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

    testWidgets('a bundled photo for every case, the drawing beneath it', (
      tester,
    ) async {
      final photographed = demoCases.first;
      final photo = photoFor(photographed);
      await tester.pumpWidget(
        MaterialApp(home: CaseArtwork(file: photographed, height: 120)),
      );
      // The drawing stays underneath in case the asset fails.
      expect(find.byType(DossierArt), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
      expect(find.bySemanticsLabel(photo.alt), findsOneWidget);
      expect(find.text('Photo · ${photo.credit}'), findsOneWidget);

      // A thumbnail is too small to carry the credit legibly.
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 160,
              child: CaseArtwork(file: photographed, height: 100),
            ),
          ),
        ),
      );
      expect(find.byType(Image), findsOneWidget);
      expect(find.textContaining('Photo ·'), findsNothing);

      // A case written before the stock has no photo of its own: it gets a
      // themed one, and its generated illustration is not shown.
      final generated = CaseFile.fromJson({
        ...photographed.toJson(),
        'id': 'daily-2026-11-30',
        'art_url': 'https://cdn.test/a.png',
      });
      await tester.pumpWidget(
        MaterialApp(home: CaseArtwork(file: generated, height: 120)),
      );
      expect(find.byType(DossierArt), findsOneWidget);
      final shown = tester.widget<Image>(find.byType(Image));
      expect((shown.image as AssetImage).assetName, startsWith('assets/'));

      // A stock case names its photo in the payload.
      final stock = CaseFile.fromJson({
        ...generated.toJson(),
        'photo': 'case-005',
      });
      expect(photoFor(stock).asset, 'assets/cases/case-005.jpg');
    });

    test('cases without their own photo get one matched to their theme', () {
      CaseFile themed(String title, String summary, {String cat = 'Civil'}) =>
          CaseFile.fromJson({
            ...demoCases.first.toJson(),
            'id': 'daily-test',
            'title': title,
            'subtitle': '',
            'summary': summary,
            'category': cat,
          });
      String asset(CaseFile f) => photoFor(f).asset;
      expect(
        asset(themed('The Burnt Risotto', 'A chef and a restaurant kitchen.')),
        'assets/cases/theme-kitchen.jpg',
      );
      expect(
        asset(themed('The Leaked Paper', 'Students, an exam, a teacher.')),
        'assets/cases/theme-classroom.jpg',
      );
      expect(
        asset(themed('The Dented Bumper', 'A car in a parking lot.')),
        'assets/cases/theme-road.jpg',
      );
      expect(
        asset(themed('The Unpaid Invoice', 'A contract and a late payment.')),
        'assets/cases/theme-desk.jpg',
      );
      // Nothing matches: the room fits the kind of case.
      expect(
        asset(themed('A Question', 'Who knew what, and when?')),
        'assets/cases/scene-deliberation.jpg',
      );
      expect(
        asset(themed('A Question', 'Who knew?', cat: 'Criminal')),
        'assets/cases/scene-courtroom.jpg',
      );
    });

    test('every bundled photo is an asset in the pubspec folder', () {
      for (final p in casePhotos.values) {
        expect(p.asset, startsWith('assets/cases/'));
        expect(p.alt, isNotEmpty);
        expect(p.credit, contains('·'));
      }
    });
  });

  group('screens', () {
    late JuryController state;
    setUp(() {
      state = JuryController(
        demoRepository: DemoRepository(latency: Duration.zero),
        simulationInterval: const Duration(days: 1),
        talkPace: Duration.zero,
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

    testWidgets('the Holdout: answer five jurors, seal, see the stars', (
      tester,
    ) async {
      await launch(tester);
      final file = state.cases.first;
      final holdout = holdoutFor(file)!;
      await tapText(tester, 'Decide alone');
      expect(find.text('Face the room'), findsOneWidget);
      for (final e in file.evidence.take(2)) {
        await tapText(tester, e.title);
      }
      await tapText(tester, file.label(Decision.notResponsible));
      await tester.tap(find.byKey(const Key('holdout-start')));
      await tester.pumpAndSettle();
      // Answer every objection correctly: the right line, or a fair concession.
      final challenges = holdout.facing(Decision.notResponsible);
      for (final c in challenges) {
        expect(find.text(c.claim), findsOneWidget);
        if (c.concede) {
          await tester.ensureVisible(find.byKey(const Key('holdout-concede')));
          await tester.tap(find.byKey(const Key('holdout-concede')));
        } else {
          final pick = find.byKey(Key('pick-${c.answer}'));
          await tester.ensureVisible(pick);
          await tester.tap(pick);
          await tester.pumpAndSettle();
          final lines = sentencesOf(
            file.evidence.firstWhere((e) => e.id == c.answer).content,
          );
          final line = find.byKey(
            Key('line-${lines.indexWhere((l) => l.contains(c.quote!))}'),
          );
          await tester.ensureVisible(line);
          await tester.tap(line);
        }
        await tester.pumpAndSettle();
        expect(find.text(c.won), findsOneWidget);
        await tester.tap(find.byKey(const Key('holdout-next')));
        await tester.pumpAndSettle();
      }
      expect(find.text('You turned the whole room.'), findsOneWidget);
      await tester.enterText(
        find.byType(TextField).last,
        'The access log names a key, not the person holding it.',
      );
      await tester.pump();
      await tapText(tester, 'Seal my verdict');
      expect(find.text('You said'.toUpperCase()), findsOneWidget);
      expect(find.textContaining(RegExp(r'^\+\d+ points$')), findsOneWidget);
      expect(find.text('Share your verdict'), findsOneWidget);
      final record = state.player!.history.first;
      expect(record.mode, 'solo');
      expect(HoldoutScore.fromJson(record.game)!.stars, 3);
      expect(record.changedMind, isFalse);
      expect(state.streak.current, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'a wrong line costs credibility; the right exhibit gets a retry',
      (tester) async {
        await launch(tester);
        final file = state.cases.first;
        await tapText(tester, 'Decide alone');
        await tapText(tester, file.label(Decision.responsible));
        await tester.tap(find.byKey(const Key('holdout-start')));
        await tester.pumpAndSettle();
        final c = holdoutFor(file)!.facing(Decision.responsible).first;
        expect(c.concede, isFalse, reason: 'the first objection is answerable');
        final exhibit = file.evidence.firstWhere((e) => e.id == c.answer);
        final lines = sentencesOf(exhibit.content);
        final wrong = lines.indexWhere((l) => !l.contains(c.quote!));
        await tester.tap(find.byKey(Key('pick-${c.answer}')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(Key('line-$wrong')));
        await tester.tap(find.byKey(Key('line-$wrong')));
        await tester.pumpAndSettle();
        expect(
          find.text('Right exhibit, wrong line. One more try.'),
          findsOneWidget,
        );
        // A second wrong line loses the juror and a point of credibility.
        final again = lines.indexWhere(
          (l) => !l.contains(c.quote!) && l != lines[wrong],
        );
        await tester.ensureVisible(find.byKey(Key('line-$again')));
        await tester.tap(find.byKey(Key('line-$again')));
        await tester.pumpAndSettle();
        expect(find.text('−1 credibility'), findsOneWidget);
        expect(find.bySemanticsLabel('Credibility: 2 of 3'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('a case without a Holdout keeps the classic solo form', (
      tester,
    ) async {
      await launch(tester);
      final plain = CaseFile.fromJson({
        ...state.cases.first.toJson(),
        'id': 'plain-case',
      });
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .pushNamed('/solo', arguments: plain);
      await tester.pumpAndSettle();
      expect(find.text('Seal my verdict'), findsOneWidget);
      expect(find.text('Face the room'), findsNothing);
      await tapText(tester, plain.label(Decision.notResponsible));
      await tester.enterText(
        find.byType(TextField).last,
        'The access log names a key, not the person holding it.',
      );
      await tester.pump();
      await tapText(tester, 'Seal my verdict');
      expect(find.text('+20 points'), findsOneWidget);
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
      // Choosing opens Read the room; the guess is optional.
      expect(find.byKey(const Key('guess-slider')), findsOneWidget);
      expect(find.text('Drag to guess'), findsOneWidget);
      await tester.tap(find.byKey(const Key('mini-reveal')));
      await tester.pumpAndSettle();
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
