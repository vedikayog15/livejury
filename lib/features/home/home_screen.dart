import 'dart:async';

import 'package:flutter/material.dart';
import '../../core/models/models.dart';
import '../../core/models/progress.dart';
import '../../core/state/jury_controller.dart';
import '../../design/tokens.dart';
import '../../design/widgets/chamber_art.dart';
import '../../design/widgets/ambient_backdrop.dart';
import '../../design/widgets/jury_widgets.dart';
import '../solo/solo_screens.dart' show arrivalDay;

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _refreshCases);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshCases();
      // Opened from a friend's challenge link: answer it first.
      if (mounted && JuryScope.of(context).pendingChallenge != null) {
        go(context, '/challenge');
      }
    });
  }

  void _refreshCases() {
    if (mounted) unawaited(JuryScope.of(context).refreshCaseLibrary());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = JuryScope.of(context);
    final featured = s.cases.first;
    final resume =
        s.room != null &&
        s.room!.stage != RoundStage.complete &&
        s.room!.stage != RoundStage.cancelled;
    final expanded = JSpace.isExpanded(context);
    return JuryPage(
      tab: 0,
      wide: expanded,
      child: EntryReveal(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: expanded
              ? _wide(s, featured, resume)
              : _narrow(s, featured, resume),
        ),
      ),
    );
  }

  /// Phone and tablet: one column, in reading order.
  List<Widget> _narrow(JuryController s, CaseFile featured, bool resume) => [
    const SizedBox(height: 16),
    _greeting(s),
    const SizedBox(height: 28),
    ..._headline(s),
    const SizedBox(height: 26),
    ..._featured(s, featured, resume),
    const SizedBox(height: 22),
    ..._today(s),
    const SizedBox(height: 22),
    _roomActions(),
    const SizedBox(height: 14),
    _browseAll(s),
    const SizedBox(height: 26),
    _quote(),
    const SizedBox(height: 24),
    _footerNote(s),
  ];

  /// Laptop and desktop: the invitation and the featured case hold the primary
  /// column while the browsable library sits beside them, so the whole lobby is
  /// visible without scrolling on a standard laptop.
  List<Widget> _wide(JuryController s, CaseFile featured, bool resume) => [
    // The top bar already carries identity and notifications, so the in-page
    // greeting would only repeat it here.
    const SizedBox(height: 18),
    // Row one: the invitation beside the note, the same height.
    IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: _headline(s),
            ),
          ),
          const SizedBox(width: 36),
          Expanded(flex: 5, child: _quote(compact: true)),
        ],
      ),
    ),
    const SizedBox(height: 30),
    // Row two: today's case beside today's ritual, their labels and first
    // cards on the same lines.
    Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 6,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: _featured(s, featured, resume),
          ),
        ),
        const SizedBox(width: 36),
        Expanded(
          flex: 5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(child: Eyebrow('Your daily ritual')),
                  Text(
                    s.streak.current > 0
                        ? '${s.streak.current} DAY STREAK'
                        : 'NEW EACH DAY',
                    style: JType.caption.copyWith(
                      fontSize: 10,
                      color: JColors.muted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 13),
              ..._today(s),
              const SizedBox(height: 12),
              _browseAll(s),
              const SizedBox(height: 12),
              _roomActions(),
            ],
          ),
        ),
      ],
    ),
    const SizedBox(height: 30),
    _footerNote(s),
  ];

  /// The daily ritual: a sixty-second case and the streak it keeps alive.
  List<Widget> _today(JuryController s) {
    final m = s.mini;
    final answered = s.soloRecordFor(m.key) != null;
    final streak = s.streak;
    final days = playedDays(s.player!.history);
    final today = indiaToday();
    return [
      HoverLift(
        child: Material(
          color: JColors.surface,
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            key: const Key('daily-mini'),
            onTap: () => go(context, '/mini'),
            borderRadius: BorderRadius.circular(22),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  const DepthIcon(
                    Icons.bolt_rounded,
                    tone: DepthTone.apricot,
                    size: 50,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Eyebrow('Daily mini · 60 seconds'),
                        const SizedBox(height: 5),
                        Text(m.title, style: JType.display(20)),
                        const SizedBox(height: 4),
                        Text(
                          answered
                              ? 'Answered. See how everyone voted.'
                              : m.question,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: JColors.muted,
                            fontSize: 12,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    answered
                        ? Icons.check_circle_rounded
                        : Icons.arrow_forward_rounded,
                    color: answered ? JColors.success : JColors.ink,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 12),
      HoverLift(
        child: Material(
          color: JColors.surface,
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            key: const Key('streak-strip'),
            onTap: () => go(context, '/streak'),
            borderRadius: BorderRadius.circular(22),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  const DepthIcon(
                    Icons.local_fire_department_outlined,
                    tone: DepthTone.clay,
                    size: 50,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                streak.current == 0
                                    ? 'Start a streak today'
                                    : '${streak.current}-day streak',
                                style: JType.display(20),
                              ),
                            ),
                            if (streak.freezes > 0) ...[
                              const SizedBox(width: 10),
                              Tooltip(
                                message:
                                    '${streak.freezes} streak '
                                    '${streak.freezes == 1 ? 'freeze' : 'freezes'} ready',
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.ac_unit_rounded,
                                      size: 15,
                                      color: JColors.brand,
                                    ),
                                    const SizedBox(width: 2),
                                    Text(
                                      '${streak.freezes}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                        color: JColors.brand,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 10),
                        // Seven days need ~200px; shrink rather than
                        // overflow on the narrowest phones.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Row(
                            children: [
                              for (var i = 6; i >= 0; i--) ...[
                                _DayDot(
                                  day: today.subtract(Duration(days: i)),
                                  done: days.contains(
                                    today.subtract(Duration(days: i)),
                                  ),
                                  frozen: streak.frozen.contains(
                                    today.subtract(Duration(days: i)),
                                  ),
                                  isToday: i == 0,
                                ),
                                if (i > 0) const SizedBox(width: 6),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.calendar_month_outlined),
                ],
              ),
            ),
          ),
        ),
      ),
    ];
  }

  Widget _greeting(JuryController s) => Row(
    children: [
      InkWell(
        onTap: () => go(context, '/profile'),
        borderRadius: BorderRadius.circular(16),
        child: Avatar(s.player!.name, size: 48),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tierFor(s.player!.points).name.toUpperCase(),
              style: const TextStyle(
                fontSize: 9,
                letterSpacing: 1.4,
                color: JColors.brand,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              'Welcome back, ${s.player!.name.split(' ').first}',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
      const SizedBox(width: 6),
      FrostedSurface(
        radius: 18,
        child: IconButton(
          tooltip: 'Notifications',
          onPressed: () => go(context, '/notifications'),
          icon: Badge(
            isLabelVisible: s.unread > 0,
            smallSize: 6,
            backgroundColor: JColors.brand,
            child: const Icon(Icons.notifications_none_rounded, size: 23),
          ),
        ),
      ),
    ],
  );

  List<Widget> _headline(JuryController s) => [
    Text('Your next\nplot twist awaits.', style: JType.display(37)),
    const SizedBox(height: 12),
    Row(
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: const BoxDecoration(
            color: JColors.brand,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            s.isDemo
                ? 'A room for curious minds. Try the full demo.'
                : 'A room for curious minds. Find your people.',
            style: const TextStyle(
              color: JColors.muted,
              fontSize: 12,
              height: 1.5,
            ),
          ),
        ),
      ],
    ),
  ];

  List<Widget> _featured(JuryController s, CaseFile featured, bool resume) => [
    Row(
      children: [
        Expanded(
          child: Eyebrow(
            featured.dailyReleaseDate == null
                ? 'Tonight’s featured case'
                : (s.weeklyIsCurrent ? 'This week’s case' : 'Latest case'),
          ),
        ),
        Text(
          '01 / ${s.cases.length.toString().padLeft(2, '0')}',
          style: JType.caption.copyWith(fontSize: 10, color: JColors.muted),
        ),
      ],
    ),
    const SizedBox(height: 13),
    Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: JColors.ink,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: JColors.ink.withValues(alpha: .2),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              CaseArtwork(file: featured, height: 206),
              Positioned(
                top: 18,
                left: 18,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: JColors.ink.withValues(alpha: .64),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: JColors.surface.withValues(alpha: .15),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.auto_awesome_outlined,
                        size: 12,
                        color: JColors.accent,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        featured.dailyReleaseDate == null
                            ? 'THE STARTER CASE'
                            : 'FICTION',
                        style: const TextStyle(
                          fontSize: 8,
                          color: JColors.surface,
                          letterSpacing: 1,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 18,
                right: 18,
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: JColors.ink.withValues(alpha: .5),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: JColors.surface.withValues(alpha: .15),
                    ),
                  ),
                  child: const Icon(
                    Icons.north_east,
                    size: 15,
                    color: JColors.surface,
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(featured.title, style: JType.display(32, JColors.surface)),
                const SizedBox(height: 9),
                Text(
                  featured.subtitle,
                  style: const TextStyle(
                    color: JColors.onDarkMuted,
                    fontSize: 12,
                    height: 1.65,
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 14,
                  runSpacing: 8,
                  children: [
                    _Meta(Icons.balance_outlined, featured.category),
                    const _Meta(Icons.group_outlined, 'Group play'),
                    _Meta(Icons.schedule_rounded, '${featured.minutes} min'),
                    if (!featured.isComplete(indiaToday()))
                      _Meta(
                        Icons.lock_clock_outlined,
                        'New exhibit ${arrivalDay(featured.completeOn!)}',
                      )
                    else if (canRevisit(s.soloRecordFor(featured.id), featured))
                      const _Meta(
                        Icons.find_in_page_outlined,
                        'New evidence is in',
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                PrimaryButton(
                  resume ? 'Resume your room' : 'Find my jury',
                  citron: true,
                  loading: s.busy,
                  onPressed: () async {
                    if (resume) {
                      go(context, s.resumeRoute);
                      return;
                    }
                    if (await s.openRoom(featured) && mounted) {
                      go(context, '/room');
                    }
                  },
                ),
                if (!resume) ...[
                  const SizedBox(height: 8),
                  Center(
                    child: TextButton.icon(
                      onPressed: () =>
                          go(context, '/solo', arguments: featured),
                      style: TextButton.styleFrom(
                        foregroundColor: JColors.surface,
                      ),
                      icon: Icon(
                        s.soloRecordFor(featured.id) == null
                            ? Icons.person_outline_rounded
                            : Icons.bar_chart_rounded,
                        size: 18,
                      ),
                      label: Text(
                        s.soloRecordFor(featured.id) == null
                            ? 'Decide alone'
                            : 'Your verdict · how everyone voted',
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    ),
  ];

  Widget _roomActions() => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: _RoomAction(
          icon: Icons.group_add_outlined,
          title: 'Private room',
          detail: 'Make it your circle.',
          tone: DepthTone.violet,
          onTap: () => go(context, '/matchmaking', arguments: 'create'),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: _RoomAction(
          icon: Icons.dialpad_rounded,
          title: 'Join with code',
          detail: 'An invitation is waiting.',
          tone: DepthTone.forest,
          onTap: () => go(context, '/matchmaking', arguments: 'join'),
        ),
      ),
    ],
  );

  Widget _browseAll(JuryController s) => HoverLift(
    distance: 2,
    child: Material(
      color: JColors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        key: const Key('browse-cases'),
        onTap: () => go(context, '/cases', replace: true),
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          child: Row(
            children: [
              const DepthIcon(
                Icons.folder_copy_outlined,
                tone: DepthTone.glow,
                size: 40,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  'Browse all ${s.cases.length} cases',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const Icon(Icons.arrow_forward_rounded, size: 20),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _quote({bool compact = false}) => Container(
    width: double.infinity,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(24),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          JColors.secondary,
          Color.lerp(JColors.accent, JColors.surface, .72)!,
        ],
      ),
    ),
    child: Stack(
      children: [
        Positioned(
          right: -20,
          top: -14,
          child: Transform.rotate(
            angle: .3,
            child: Icon(
              Icons.format_quote_rounded,
              size: 150,
              color: JColors.brand.withValues(alpha: .08),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.all(compact ? 22 : 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Eyebrow('A note before you enter'),
              SizedBox(height: compact ? 10 : 15),
              Text(
                'Be willing to\nbe persuaded.',
                style: JType.display(compact ? 26 : 29),
              ),
              const SizedBox(height: 12),
              const Text(
                'A changed mind is a sign of thought,\nnot defeat.',
                style: TextStyle(
                  color: JColors.muted,
                  fontSize: 12,
                  height: 1.7,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _footerNote(JuryController s) => Center(
    child: Text(
      s.isDemo
          ? 'DEMO EXPERIENCE · FICTIONAL CASES'
          : 'FICTIONAL CASES · REAL PERSPECTIVES',
      style: const TextStyle(
        color: JColors.muted,
        fontSize: 9,
        letterSpacing: 1.2,
      ),
    ),
  );
}

/// The short guide to how a case works, shared by the lobby and the cases tab.
void showHowToPlay(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (ctx) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'A little curiosity\ngoes a long way.',
            style: JType.display(32),
          ),
          const SizedBox(height: 20),
          const InfoRow(
            icon: Icons.search_rounded,
            title: '01 · Examine the evidence',
            subtitle:
                'Read every exhibit. Notice what it establishes and what it leaves open.',
          ),
          const InfoRow(
            icon: Icons.forum_outlined,
            title: '02 · Hear another perspective',
            subtitle:
                'Seal a private first impression. Compare arguments with your fellow jurors.',
          ),
          const InfoRow(
            icon: Icons.how_to_vote_outlined,
            title: '03 · Make a considered call',
            subtitle:
                'Vote with a reason. Earn points for reviewing, explaining, and citing evidence.',
          ),
          const SizedBox(height: 20),
          PrimaryButton('I’m ready', onPressed: () => Navigator.pop(ctx)),
        ],
      ),
    ),
  ),
);

class _Meta extends StatelessWidget {
  const _Meta(this.icon, this.text);
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 14, color: JColors.accent),
      const SizedBox(width: 5),
      Text(
        text,
        style: const TextStyle(color: JColors.onDarkMuted, fontSize: 11),
      ),
    ],
  );
}

class _RoomAction extends StatelessWidget {
  const _RoomAction({
    required this.icon,
    required this.title,
    required this.detail,
    required this.tone,
    required this.onTap,
  });
  final IconData icon;
  final String title, detail;
  final DepthTone tone;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => HoverLift(
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: JDepth.card,
      ),
      child: Material(
        color: JColors.surface,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Container(
            padding: const EdgeInsets.all(17),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: JColors.surface),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [JColors.surface, tone.light.withValues(alpha: .08)],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DepthIcon(icon, tone: tone, size: 44),
                const SizedBox(height: 18),
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  detail,
                  style: const TextStyle(
                    fontSize: 11,
                    color: JColors.muted,
                    height: 1.6,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class CaseRow extends StatelessWidget {
  const CaseRow({super.key, required this.file});
  final CaseFile file;
  @override
  Widget build(BuildContext context) => HoverLift(
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: JDepth.card,
      ),
      child: Material(
        color: JColors.surface,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: () => go(context, '/case-preview', arguments: file),
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 86,
                  height: 100,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: JColors.ink,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: CaseArtwork(file: file, height: 100),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${file.category.toUpperCase()} · FILE ${file.number}',
                        style: const TextStyle(
                          fontSize: 8,
                          color: JColors.brand,
                          fontWeight: FontWeight.w700,
                          letterSpacing: .8,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(file.title, style: JType.display(22)),
                      const SizedBox(height: 8),
                      Text(
                        '${file.minutes} min · ${file.evidence.length} ${file.evidence.length == 1 ? 'exhibit' : 'exhibits'}',
                        style: const TextStyle(
                          color: JColors.muted,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 19,
                  color: JColors.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _DayDot extends StatelessWidget {
  const _DayDot({
    required this.day,
    required this.done,
    required this.isToday,
    this.frozen = false,
  });
  final DateTime day;
  final bool done, isToday;

  /// A missed day that a streak freeze covered.
  final bool frozen;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: done
              ? JColors.brand
              : frozen
              ? JColors.blue
              : JColors.secondary,
          border: isToday ? Border.all(color: JColors.accent, width: 2) : null,
        ),
        child: done
            ? const Icon(Icons.check_rounded, size: 13, color: JColors.surface)
            : frozen
            ? const Icon(Icons.ac_unit_rounded, size: 12, color: JColors.ink)
            : null,
      ),
      const SizedBox(height: 3),
      Text(
        const ['M', 'T', 'W', 'T', 'F', 'S', 'S'][day.weekday - 1],
        style: const TextStyle(fontSize: 9, color: JColors.muted),
      ),
    ],
  );
}
