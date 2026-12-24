import 'package:flutter/material.dart';
import '../../core/models/progress.dart';
import '../../core/state/jury_controller.dart';
import '../../design/tokens.dart';
import '../../design/widgets/jury_widgets.dart';

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// The streak calendar: every day with a verdict, month by month.
class StreakScreen extends StatefulWidget {
  const StreakScreen({super.key});
  @override
  State<StreakScreen> createState() => _StreakScreenState();
}

class _StreakScreenState extends State<StreakScreen> {
  late DateTime _month = DateTime.utc(indiaToday().year, indiaToday().month);

  @override
  Widget build(BuildContext context) {
    final s = JuryScope.of(context);
    final history = s.player!.history;
    final days = playedDays(history);
    final streak = streakFor(history);
    final today = indiaToday();
    final streakBadges = badgesFor(
      s.player!,
    ).where((b) => b.tone == 4).toList();
    final canGoForward = _month.isBefore(DateTime.utc(today.year, today.month));
    final yesterday = today.subtract(const Duration(days: 1));
    final savedYesterday = streak.frozen.contains(yesterday);
    return JuryPage(
      title: 'Your streak',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 16),
          // The number that matters, large, with what to do about it today.
          Panel(
            color: JColors.ink,
            padding: 22,
            child: Row(
              children: [
                const DepthIcon(
                  Icons.local_fire_department_outlined,
                  tone: DepthTone.apricot,
                  size: 60,
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${streak.current}',
                        style: JType.display(46, JColors.surface),
                      ),
                      Text(
                        streak.current == 1 ? 'day streak' : 'day streak',
                        style: const TextStyle(
                          color: JColors.onDarkMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        streak.playedToday
                            ? 'Today is in. Come back tomorrow to keep it going.'
                            : savedYesterday && streak.current > 0
                            ? 'A freeze covered yesterday. One verdict today keeps it going.'
                            : streak.current > 0
                            ? 'One verdict today keeps it alive. The mini takes a minute.'
                            : 'Give one verdict today to start a streak.',
                        style: const TextStyle(
                          color: JColors.surface,
                          fontSize: 13,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _Figure(
                  icon: Icons.emoji_events_outlined,
                  tone: DepthTone.violet,
                  value: '${streak.longest}',
                  label: 'Best streak',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Figure(
                  icon: Icons.event_available_outlined,
                  tone: DepthTone.forest,
                  value: '${days.length}',
                  label: 'Days played',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Freezes(streak: streak),
          const SizedBox(height: 28),
          SectionHeading('Calendar'),
          const SizedBox(height: 12),
          Panel(
            padding: 16,
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Previous month',
                      onPressed: () => setState(
                        () => _month = DateTime.utc(
                          _month.year,
                          _month.month - 1,
                        ),
                      ),
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    Expanded(
                      child: Text(
                        '${_months[_month.month - 1]} ${_month.year}',
                        textAlign: TextAlign.center,
                        style: JType.display(20),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Next month',
                      onPressed: canGoForward
                          ? () => setState(
                              () => _month = DateTime.utc(
                                _month.year,
                                _month.month + 1,
                              ),
                            )
                          : null,
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _MonthGrid(
                  month: _month,
                  played: days,
                  frozen: streak.frozen,
                  today: today,
                ),
                const SizedBox(height: 14),
                const Divider(),
                const SizedBox(height: 12),
                const Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 20,
                  runSpacing: 8,
                  children: [
                    _Legend(filled: true, label: 'Verdict given'),
                    _Legend(filled: true, frozen: true, label: 'Freeze used'),
                    _Legend(filled: false, label: 'Today'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          SectionHeading('Streak badges'),
          const SizedBox(height: 12),
          for (final b in streakBadges)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Panel(
                padding: 14,
                child: Row(
                  children: [
                    b.earned
                        ? DepthIcon(b.icon, tone: DepthTone.apricot, size: 42)
                        : Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(color: JColors.border),
                            ),
                            child: Icon(b.icon, size: 20, color: JColors.muted),
                          ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            b.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            b.description,
                            style: const TextStyle(
                              color: JColors.muted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      b.earned
                          ? Icons.check_circle_outline
                          : Icons.lock_outline,
                      size: 18,
                      color: b.earned ? JColors.success : JColors.muted,
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({
    required this.icon,
    required this.tone,
    required this.value,
    required this.label,
  });
  final IconData icon;
  final DepthTone tone;
  final String value, label;
  @override
  Widget build(BuildContext context) => Panel(
    padding: 16,
    child: Row(
      children: [
        DepthIcon(icon, tone: tone, size: 40),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value, style: JType.display(24)),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: JColors.muted, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// How many freezes are held, and how the next is earned.
class _Freezes extends StatelessWidget {
  const _Freezes({required this.streak});
  final Streak streak;
  @override
  Widget build(BuildContext context) {
    final next = streak.toNextFreeze;
    return Panel(
      key: const Key('streak-freezes'),
      padding: 16,
      child: Row(
        children: [
          const DepthIcon(
            Icons.ac_unit_rounded,
            tone: DepthTone.glow,
            size: 40,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  streak.freezes == 0
                      ? 'No streak freezes ready'
                      : '${streak.freezes} of $maxFreezes streak freezes ready',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 3),
                Text(
                  next == null
                      ? 'You hold the most. A freeze covers a missed day on its own.'
                      : 'Every $freezeEvery days in a row earns one; $next more '
                            'to go. A freeze covers a missed day on its own.',
                  style: const TextStyle(color: JColors.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          for (var i = 0; i < maxFreezes; i++)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Icon(
                Icons.ac_unit_rounded,
                size: 18,
                color: i < streak.freezes ? JColors.brand : JColors.border,
              ),
            ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({
    required this.filled,
    required this.label,
    this.frozen = false,
  });
  final bool filled, frozen;
  final String label;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: frozen
              ? JColors.blue
              : filled
              ? JColors.brand
              : null,
          border: filled ? null : Border.all(color: JColors.accent, width: 2),
        ),
      ),
      const SizedBox(width: 6),
      Text(label, style: const TextStyle(fontSize: 12, color: JColors.muted)),
    ],
  );
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.played,
    required this.frozen,
    required this.today,
  });
  final DateTime month, today;
  final Set<DateTime> played, frozen;
  @override
  Widget build(BuildContext context) {
    final first = DateTime.utc(month.year, month.month);
    final daysInMonth = DateTime.utc(month.year, month.month + 1, 0).day;
    final lead = first.weekday - 1;
    final cells = lead + daysInMonth;
    return Column(
      children: [
        Row(
          children: [
            for (final d in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
              Expanded(
                child: Center(
                  child: Text(
                    d,
                    style: JType.caption.copyWith(
                      color: JColors.muted,
                      fontSize: 10,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        for (var row = 0; row * 7 < cells; row++)
          Row(
            children: [
              for (var col = 0; col < 7; col++)
                Expanded(child: _cell(row * 7 + col - lead + 1, daysInMonth)),
            ],
          ),
      ],
    );
  }

  Widget _cell(int day, int daysInMonth) {
    if (day < 1 || day > daysInMonth) {
      return const AspectRatio(aspectRatio: 1, child: SizedBox());
    }
    final date = DateTime.utc(month.year, month.month, day);
    final done = played.contains(date);
    final iced = !done && frozen.contains(date);
    final isToday = date == today;
    return AspectRatio(
      aspectRatio: 1,
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Semantics(
          label:
              '$day ${_months[month.month - 1]}${done
                  ? ', verdict given'
                  : iced
                  ? ', covered by a streak freeze'
                  : ''}',
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: done
                  ? const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF8A78E6), JColors.brand],
                    )
                  : null,
              color: iced
                  ? JColors.blue
                  : done || date.isAfter(today)
                  ? null
                  : JColors.secondary,
              border: isToday
                  ? Border.all(color: JColors.accent, width: 2.5)
                  : null,
            ),
            child: ExcludeSemantics(
              child: Text(
                '$day',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: done || isToday
                      ? FontWeight.w800
                      : FontWeight.w500,
                  color: done
                      ? JColors.surface
                      : date.isAfter(today)
                      ? JColors.muted.withValues(alpha: .5)
                      : JColors.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
