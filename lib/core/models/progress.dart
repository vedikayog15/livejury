import 'package:flutter/material.dart';
import 'models.dart';
import 'play.dart';

/// Experience tiers. Points are earned by playing carefully, never by agreeing,
/// so a tier reflects time spent thinking at the table.
class JurorTier {
  const JurorTier(this.name, this.minPoints, this.icon);
  final String name;
  final int minPoints;
  final IconData icon;
}

const jurorTiers = [
  JurorTier('Newcomer', 0, Icons.chair_alt_outlined),
  JurorTier('Juror', 100, Icons.gavel_rounded),
  JurorTier('Seasoned Juror', 300, Icons.balance_rounded),
  JurorTier('Foreperson', 750, Icons.record_voice_over_outlined),
  JurorTier('Arbiter', 1500, Icons.workspace_premium_outlined),
  JurorTier('Grand Arbiter', 3000, Icons.military_tech_outlined),
];

JurorTier tierFor(int points) =>
    jurorTiers.lastWhere((t) => points >= t.minPoints);

JurorTier? nextTier(int points) {
  for (final t in jurorTiers) {
    if (t.minPoints > points) return t;
  }
  return null;
}

/// Progress from the current tier to the next, 0–1. 1 at the top tier.
double tierProgress(int points) {
  final current = tierFor(points), next = nextTier(points);
  if (next == null) return 1;
  return (points - current.minPoints) / (next.minPoints - current.minPoints);
}

/// The calendar day in India, where the daily case changes over.
DateTime indiaDay(DateTime instant) {
  final t = instant.toUtc().add(const Duration(hours: 5, minutes: 30));
  return DateTime.utc(t.year, t.month, t.day);
}

DateTime indiaToday([DateTime? now]) => indiaDay(now ?? DateTime.now());

/// Days on which the juror gave a verdict, or took a second look at one.
Set<DateTime> playedDays(List<CaseRecord> history) => {
  for (final r in history) ...[
    indiaDay(r.date),
    if (r.revisit != null) indiaDay(r.revisit!.date),
  ],
};

/// Every [freezeEvery] days in a row earns a freeze, up to [maxFreezes] held.
/// A freeze covers one missed day on its own, so a streak survives it.
const freezeEvery = 7, maxFreezes = 2;

class Streak {
  const Streak(
    this.current,
    this.longest,
    this.playedToday, {
    this.freezes = 0,
    this.frozen = const {},
  });
  final int current, longest;
  final bool playedToday;

  /// Freezes held now, ready for the next missed day.
  final int freezes;

  /// Missed days a freeze covered.
  final Set<DateTime> frozen;

  /// Played days in a row still needed for the next freeze, or null when
  /// already holding the most.
  int? get toNextFreeze =>
      freezes >= maxFreezes ? null : freezeEvery - current % freezeEvery;
}

/// Walks every day from the first verdict. A played day extends the run and
/// may earn a freeze; a missed day spends one if any is held, or ends the
/// run. Today only counts once played, so a streak survives until the day is
/// actually over. Freezes are worked out from history alone, so every device
/// agrees and nothing needs storing.
Streak streakFor(List<CaseRecord> history, [DateTime? now]) {
  final days = playedDays(history);
  final today = indiaToday(now);
  final playedToday = days.contains(today);
  if (days.isEmpty) return const Streak(0, 0, false);
  final end = playedToday ? today : today.subtract(const Duration(days: 1));
  var cursor = days.reduce((a, b) => a.isBefore(b) ? a : b);
  var run = 0, longest = 0, freezes = 0;
  final frozen = <DateTime>{};
  while (!cursor.isAfter(end)) {
    if (days.contains(cursor)) {
      run++;
      if (run % freezeEvery == 0 && freezes < maxFreezes) freezes++;
      if (run > longest) longest = run;
    } else if (run > 0 && freezes > 0) {
      freezes--;
      frozen.add(cursor);
    } else {
      run = 0;
    }
    cursor = cursor.add(const Duration(days: 1));
  }
  return Streak(run, longest, playedToday, freezes: freezes, frozen: frozen);
}

/// Whether a solo verdict can be revisited now: a weekly case whose late
/// evidence arrived after the verdict, within the case's week, once.
bool canRevisit(CaseRecord? r, CaseFile? c, [DateTime? now]) {
  if (r == null || c == null || r.isRoom || r.revisit != null) return false;
  final complete = c.completeOn, release = c.releaseDay;
  if (complete == null || release == null) return false;
  final today = indiaToday(now);
  return !today.isBefore(complete) &&
      !today.isAfter(release.add(const Duration(days: 6))) &&
      indiaDay(r.date).isBefore(complete);
}

class JuryBadge {
  const JuryBadge(
    this.name,
    this.icon,
    this.description,
    this.earned,
    this.tone,
  );
  final String name, description;
  final IconData icon;
  final bool earned;

  /// Index into the depth tones, so related badges share a colour.
  final int tone;
}

List<JuryBadge> badgesFor(PlayerData p, [DateTime? now]) {
  final h = p.history;
  final streak = streakFor(h, now);
  final longest = streak.longest;
  int count(bool Function(CaseRecord) test) => h.where(test).length;
  return [
    JuryBadge(
      'Close reader',
      Icons.auto_stories_outlined,
      'Review every exhibit in a completed case.',
      h.any((r) => r.reviewed >= 4),
      0,
    ),
    JuryBadge(
      'Evidence advocate',
      Icons.attach_file_rounded,
      'Reference evidence during a completed discussion.',
      h.any((r) => r.citations > 0),
      0,
    ),
    JuryBadge(
      'Open mind',
      Icons.psychology_outlined,
      'Revise your first impression after deliberating.',
      h.any((r) => r.changedMind),
      1,
    ),
    JuryBadge(
      'Persuader',
      Icons.record_voice_over_outlined,
      'Win over all five jurors in a Holdout.',
      h.any((r) => (HoldoutScore.fromJson(r.game)?.stars ?? 0) == 3),
      1,
    ),
    JuryBadge(
      'Swayed the room',
      Icons.forum_outlined,
      'Bring a juror round to your view in a live room.',
      h.any((r) => r.swayed > 0),
      1,
    ),
    JuryBadge(
      'Second look',
      Icons.find_in_page_outlined,
      'Revisit a weekly verdict when late evidence arrives.',
      h.any((r) => r.revisit != null),
      2,
    ),
    JuryBadge(
      'Regular at the table',
      Icons.chair_alt_outlined,
      'Complete five cases with a jury.',
      count((r) => r.isRoom) >= 5,
      1,
    ),
    JuryBadge(
      'Lone voice',
      Icons.campaign_outlined,
      'Hold a verdict most jurors did not share.',
      h.any((r) => r.minority),
      2,
    ),
    JuryBadge(
      'Solo sleuth',
      Icons.person_search_outlined,
      'Give five solo verdicts.',
      count((r) => r.mode == 'solo' || r.mode == 'daily') >= 5,
      2,
    ),
    JuryBadge(
      'Quick thinker',
      Icons.bolt_rounded,
      'Answer five daily mini cases.',
      count((r) => r.mode == 'mini') >= 5,
      3,
    ),
    JuryBadge(
      'Mind reader',
      Icons.insights_outlined,
      'Guess how a case split to within five points.',
      h.any((r) => r.guess != null && r.guess!.scored && r.guess!.off <= 5),
      3,
    ),
    JuryBadge(
      'Fresh verdict',
      Icons.wb_sunny_outlined,
      'Give a verdict on a new case in its first week.',
      h.any((r) => r.mode == 'daily'),
      3,
    ),
    JuryBadge(
      'Three in a row',
      Icons.local_fire_department_outlined,
      'Play three days in a row.',
      longest >= 3,
      4,
    ),
    JuryBadge(
      'Week on the bench',
      Icons.calendar_month_outlined,
      'Play seven days in a row.',
      longest >= 7,
      4,
    ),
    JuryBadge(
      'Month of verdicts',
      Icons.event_available_outlined,
      'Play thirty days in a row.',
      longest >= 30,
      4,
    ),
    JuryBadge(
      'Twenty-five cases',
      Icons.workspace_premium_outlined,
      'Complete twenty-five cases of any kind.',
      h.length >= 25,
      5,
    ),
  ];
}

class Personality {
  const Personality(this.name, this.icon, this.description);
  final String name, description;
  final IconData icon;
}

/// How a juror tends to decide, from their own verdicts. Needs three cases
/// with a recorded vote before it says anything.
Personality? personalityFor(List<CaseRecord> history) {
  final voted = history.where((r) => r.vote != null).toList();
  if (voted.length < 3) return null;
  final n = voted.length;
  double share(bool Function(CaseRecord) test) => voted.where(test).length / n;
  final rooms = history.where((r) => r.isRoom).toList();
  if (rooms.length >= 2 &&
      rooms.where((r) => r.swayed > 0).length * 2 >= rooms.length) {
    return const Personality(
      'The Persuader',
      Icons.record_voice_over_outlined,
      'Rooms move when you speak. You bring jurors round with the record.',
    );
  }
  final citeShare = rooms.isEmpty
      ? 0.0
      : rooms.where((r) => r.citations > 0).length / rooms.length;
  final changeShare = rooms.isEmpty
      ? 0.0
      : rooms.where((r) => r.changedMind).length / rooms.length;
  if (share((r) => r.minority) >= .4) {
    return const Personality(
      'The Lone Voice',
      Icons.campaign_outlined,
      'You often see a case differently from the room, and you say so.',
    );
  }
  if (rooms.length >= 2 && citeShare >= .6) {
    return const Personality(
      'The Evidence Hunter',
      Icons.manage_search_rounded,
      'You bring exhibits into every argument. The record is your ground.',
    );
  }
  if (rooms.length >= 2 && changeShare >= .3) {
    return const Personality(
      'The Open Mind',
      Icons.psychology_outlined,
      'You let a good argument move you. Deliberation works on you.',
    );
  }
  if (share((r) => r.vote == Decision.notResponsible) >= .7) {
    return const Personality(
      'The Skeptic',
      Icons.help_outline_rounded,
      'You need the evidence to carry the full weight before you are convinced.',
    );
  }
  if (share((r) => r.vote == Decision.responsible) >= .7) {
    return const Personality(
      'The Straight Shooter',
      Icons.gps_fixed_rounded,
      'When the pieces line up, you are ready to make the call.',
    );
  }
  return const Personality(
    'The Balanced Juror',
    Icons.balance_rounded,
    'You weigh each case on its own. No two verdicts look alike.',
  );
}

/// A share line in the spirit of a daily puzzle: no spoilers, just your call.
String shareText({
  required String title,
  required Decision vote,
  required CaseSplit split,
  required String category,
  int streak = 0,
  bool mini = false,
}) {
  final yourCall = vote == Decision.responsible
      ? (category == 'Civil' ? 'Liable' : 'Guilty')
      : (category == 'Civil' ? 'Not liable' : 'Not guilty');
  final pct = split.percentFor(vote);
  final filled = (pct / 10).round().clamp(0, 10);
  final bar = '${'🟪' * filled}${'⬜' * (10 - filled)}';
  return [
    '⚖️ Live Jury${mini ? ' · Daily mini' : ''}',
    title,
    'My verdict: $yourCall',
    '$bar $pct% agreed',
    if (split.isMinority(vote)) '🗣️ I was the lone voice',
    if (streak > 1) '🔥 $streak-day streak',
    'Give yours: https://live-jury.web.app',
  ].join('\n');
}
