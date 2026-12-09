import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/models/models.dart';
import '../../core/models/play.dart';
import '../../core/models/progress.dart';
import '../../core/state/jury_controller.dart';
import '../../design/tokens.dart';
import '../../design/widgets/chamber_art.dart';
import '../../design/widgets/jury_widgets.dart';
import '../../design/widgets/motion.dart';
import '../../design/widgets/verdict_reveal.dart';
import 'holdout_screen.dart';

/// What the result screen needs to show a solo or mini verdict.
class SoloResultArgs {
  const SoloResultArgs({
    required this.caseKey,
    required this.title,
    required this.category,
    required this.mode,
    this.debrief,
  });
  final String caseKey, title, category, mode;
  final String? debrief;
}

/// A whole case, alone: read, open the evidence, decide, explain.
class SoloCaseScreen extends StatefulWidget {
  const SoloCaseScreen({super.key, required this.file});
  final CaseFile file;
  @override
  State<SoloCaseScreen> createState() => _SoloCaseScreenState();
}

class _SoloCaseScreenState extends State<SoloCaseScreen> {
  final _opened = <String>{};
  final _reason = TextEditingController();
  Decision? _choice;
  int? _guess;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  SoloResultArgs get _args => SoloResultArgs(
    caseKey: widget.file.id,
    title: widget.file.title,
    category: widget.file.category,
    mode: widget.file.dailyReleaseDate != null ? 'daily' : 'solo',
    debrief: widget.file.debrief,
  );

  @override
  Widget build(BuildContext context) {
    final s = JuryScope.of(context);
    final c = widget.file;
    if (s.soloRecordFor(c.id) != null) return SoloResultScreen(args: _args);
    final daily = c.dailyReleaseDate != null;
    final ready = _choice != null && _reason.text.trim().length >= 20;
    return JuryPage(
      title: daily ? 'This week’s case' : 'Solo verdict',
      eyebrow: daily ? 'Weekly case' : 'Play alone',
      bottom: PrimaryButton(
        'Seal my verdict',
        icon: Icons.lock_outline,
        loading: s.busy,
        onPressed: !ready
            ? null
            : () async {
                final result = await s.giveSoloVerdict(
                  c.id,
                  _choice!,
                  reason: _reason.text.trim(),
                  reviewed: _opened.length,
                  guess: _guess,
                );
                if (result != null && context.mounted) {
                  Navigator.of(
                    context,
                  ).pushReplacementNamed('/solo-result', arguments: _args);
                }
              },
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: ColoredBox(
              color: JColors.ink,
              child: CaseArtwork(file: c, height: 170),
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              StatusTag(c.category.toUpperCase()),
              const StatusTag('FICTION'),
              StatusTag('${c.minutes} MIN', icon: Icons.schedule_rounded),
            ],
          ),
          const SizedBox(height: 14),
          Text(c.title, style: JType.display(34)),
          const SizedBox(height: 8),
          Text(c.subtitle, style: const TextStyle(color: JColors.muted)),
          const SizedBox(height: 20),
          Text(c.summary, style: const TextStyle(height: 1.7)),
          const SizedBox(height: 20),
          Panel(
            color: JColors.secondary,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Eyebrow('The question'),
                const SizedBox(height: 8),
                Text(c.question, style: JType.display(20)),
                const SizedBox(height: 8),
                Text(
                  c.standard,
                  style: const TextStyle(color: JColors.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 30),
          SectionHeading('The evidence'),
          const SizedBox(height: 6),
          Text(
            'Open each exhibit. Careful reading earns points: '
            '${_opened.length} of ${c.evidence.length} opened.',
            style: const TextStyle(color: JColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 14),
          for (final e in c.evidence)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ExhibitTile(
                exhibit: e,
                opened: _opened.contains(e.id),
                onOpen: () => setState(() => _opened.add(e.id)),
              ),
            ),
          const SizedBox(height: 22),
          SectionHeading('Your verdict'),
          const SizedBox(height: 14),
          Row(
            children: [
              for (final d in Decision.values) ...[
                Expanded(
                  child: VerdictChoice(
                    label: c.label(d),
                    icon: d == Decision.responsible
                        ? Icons.gavel_rounded
                        : Icons.do_not_disturb_on_outlined,
                    selected: _choice == d,
                    onTap: () => setState(() => _choice = d),
                  ),
                ),
                if (d == Decision.responsible) const SizedBox(width: 12),
              ],
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _reason,
            minLines: 3,
            maxLines: 6,
            maxLength: 2000,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Why? Explain your call',
              helperText: 'At least 20 characters. Point to the exhibits.',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 18),
          RoomGuess(
            value: _guess,
            verdict: _choice == null ? null : c.label(_choice!),
            onChanged: (v) => setState(() => _guess = v),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

/// An exhibit that opens in place: its source, full text and the caution
/// that comes with it.
class ExhibitTile extends StatelessWidget {
  const ExhibitTile({
    super.key,
    required this.exhibit,
    required this.opened,
    required this.onOpen,
  });
  final Exhibit exhibit;
  final bool opened;
  final VoidCallback onOpen;
  @override
  Widget build(BuildContext context) => Panel(
    padding: 0,
    child: Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        onExpansionChanged: (open) {
          if (open) onOpen();
        },
        leading: DepthIcon(
          evidenceIcon(exhibit.kind),
          tone: evidenceTone(exhibit.kind),
          size: 40,
        ),
        title: Text(
          exhibit.title,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          opened ? 'Opened · ${exhibit.summary}' : exhibit.summary,
          style: const TextStyle(fontSize: 12, color: JColors.muted),
        ),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              exhibit.source,
              style: JType.caption.copyWith(color: JColors.muted, fontSize: 10),
            ),
          ),
          const SizedBox(height: 10),
          Text(exhibit.content, style: const TextStyle(height: 1.65)),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: JColors.secondary,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.lightbulb_outline, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    exhibit.caution,
                    style: const TextStyle(fontSize: 13, height: 1.55),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// One of the two verdicts, as a large tile to select.
class VerdictChoice extends StatelessWidget {
  const VerdictChoice({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: Material(
      color: selected ? JColors.ink : JColors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? JColors.ink : JColors.border,
              width: 1.5,
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                color: selected ? JColors.accent : JColors.ink,
                size: 26,
              ),
              const SizedBox(height: 10),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: selected ? JColors.surface : JColors.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The sixty-second case: read, decide, guess how the room split, then see it.
class MiniCaseScreen extends StatefulWidget {
  const MiniCaseScreen({super.key});
  @override
  State<MiniCaseScreen> createState() => _MiniCaseScreenState();
}

class _MiniCaseScreenState extends State<MiniCaseScreen> {
  Decision? _choice;
  int? _guess;

  @override
  Widget build(BuildContext context) {
    final s = JuryScope.of(context);
    final m = s.mini;
    final args = SoloResultArgs(
      caseKey: m.key,
      title: m.title,
      category: m.category,
      mode: 'mini',
    );
    if (s.soloRecordFor(m.key) != null) return SoloResultScreen(args: args);
    return JuryPage(
      title: 'Daily mini',
      eyebrow: '60-second case',
      bottom: PrimaryButton(
        'Reveal the room',
        key: const Key('mini-reveal'),
        icon: Icons.groups_2_outlined,
        loading: s.busy,
        onPressed: _choice == null
            ? null
            : () async {
                final result = await s.giveSoloVerdict(
                  m.key,
                  _choice!,
                  guess: _guess,
                );
                if (result != null && context.mounted) {
                  Navigator.of(
                    context,
                  ).pushReplacementNamed('/solo-result', arguments: args);
                }
              },
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 20),
          const DepthIcon(
            Icons.bolt_rounded,
            tone: DepthTone.apricot,
            size: 56,
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            children: [
              StatusTag(m.category.toUpperCase()),
              const StatusTag('FICTION'),
            ],
          ),
          const SizedBox(height: 12),
          Text(m.title, style: JType.display(34)),
          const SizedBox(height: 14),
          Text(m.scenario, style: const TextStyle(fontSize: 16, height: 1.7)),
          const SizedBox(height: 22),
          for (final (i, clue) in m.clues.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Panel(
                padding: 16,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DepthIcon(
                      i == 0 ? Icons.search_rounded : Icons.fact_check_outlined,
                      tone: i == 0 ? DepthTone.violet : DepthTone.glow,
                      size: 38,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Eyebrow('Clue ${i + 1}'),
                          const SizedBox(height: 4),
                          Text(clue, style: const TextStyle(height: 1.55)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 10),
          Panel(
            color: JColors.secondary,
            child: Text(m.question, style: JType.display(20)),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              for (final d in Decision.values) ...[
                Expanded(
                  child: VerdictChoice(
                    label: verdictLabel(m.category, d),
                    icon: d == Decision.responsible
                        ? Icons.gavel_rounded
                        : Icons.do_not_disturb_on_outlined,
                    selected: _choice == d,
                    onTap: () => setState(() => _choice = d),
                  ),
                ),
                if (d == Decision.responsible) const SizedBox(width: 12),
              ],
            ],
          ),
          if (_choice != null) ...[
            const SizedBox(height: 16),
            Arrive(
              child: RoomGuess(
                value: _guess,
                verdict: verdictLabel(m.category, _choice!),
                onChanged: (v) => setState(() => _guess = v),
              ),
            ),
          ],
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

/// Read the room: before the reveal, guess what share of players gave the
/// same verdict. A close guess earns a bonus once enough people have voted.
/// Optional: [value] stays null until the player moves the slider.
class RoomGuess extends StatelessWidget {
  const RoomGuess({
    super.key,
    required this.value,
    required this.onChanged,
    this.verdict,
  });
  final int? value;
  final ValueChanged<int> onChanged;

  /// The player's verdict as shown, such as "Not guilty".
  final String? verdict;
  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const DepthIcon(
              Icons.groups_2_outlined,
              tone: DepthTone.glow,
              size: 40,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Eyebrow('Read the room'),
                  const SizedBox(height: 4),
                  Text(
                    verdict == null
                        ? 'How many will agree with you?'
                        : 'How many will also say $verdict?',
                    style: JType.display(19),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          value == null ? 'Drag to guess' : '$value%',
          style: value == null
              ? const TextStyle(
                  color: JColors.muted,
                  fontWeight: FontWeight.w700,
                )
              : JType.display(36),
        ),
        Slider(
          key: const Key('guess-slider'),
          value: (value ?? 50).toDouble(),
          max: 100,
          divisions: 20,
          label: '${value ?? 50}%',
          semanticFormatterCallback: (v) => '${v.round()}% of players',
          onChanged: (v) => onChanged(v.round()),
        ),
        const Text(
          'Optional. Within 5 points earns +10, within 15 earns +5.',
          style: TextStyle(color: JColors.muted, fontSize: 12),
        ),
      ],
    ),
  );
}

/// The reveal after a solo or mini verdict: your call, the crowd, your streak
/// and a share card.
class SoloResultScreen extends StatefulWidget {
  const SoloResultScreen({super.key, required this.args});
  final SoloResultArgs args;
  @override
  State<SoloResultScreen> createState() => _SoloResultScreenState();
}

class _SoloResultScreenState extends State<SoloResultScreen> {
  CaseSplit? _split;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = JuryScope.of(context);
    final fresh = s.soloResults[widget.args.caseKey];
    if (fresh != null) {
      _split ??= fresh.split;
    } else if (_split == null) {
      s.loadSplit(widget.args.caseKey).then((v) {
        if (mounted && v != null) setState(() => _split = v);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = JuryScope.of(context);
    final a = widget.args;
    final record = s.soloRecordFor(a.caseKey);
    final fresh = s.soloResults[a.caseKey];
    final vote = fresh?.vote ?? record?.vote;
    final points = fresh != null && !fresh.alreadyGiven ? fresh.points : null;
    final guess = fresh?.guess ?? record?.guess;
    final game =
        s.holdoutScores[a.caseKey] ?? HoldoutScore.fromJson(record?.game);
    final streak = s.streak;
    final p = s.player!;
    final tier = tierFor(p.points), next = nextTier(p.points);
    return JuryPage(
      title: a.mode == 'mini' ? 'Daily mini' : 'Your verdict',
      eyebrow: switch (a.mode) {
        'mini' => '60-second case',
        'daily' => 'Weekly case',
        _ => 'Solo verdict',
      },
      bottom: PrimaryButton(
        'Share your verdict',
        icon: Icons.ios_share_rounded,
        onPressed: vote == null || _split == null
            ? null
            : () => _share(context, a, vote, _split!, streak.current),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 20),
          Text(a.title, style: JType.display(30)),
          const SizedBox(height: 18),
          Panel(
            color: JColors.ink,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(child: Eyebrow('You said', dark: true)),
                    if (points != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: JColors.accent,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '+$points points',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                            color: JColors.ink,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  vote == null ? '…' : verdictLabel(a.category, vote),
                  style: JType.display(40, JColors.surface),
                ),
                const SizedBox(height: 20),
                if (_split == null)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: CircularProgressIndicator(color: JColors.accent),
                    ),
                  )
                else
                  VerdictReveal(
                    split: _split!,
                    category: a.category,
                    yours: vote,
                    dark: true,
                  ),
              ],
            ),
          ),
          if (guess != null && vote != null) ...[
            const SizedBox(height: 14),
            _GuessCard(guess, verdict: verdictLabel(a.category, vote)),
          ],
          if (game != null) ...[
            const SizedBox(height: 14),
            HoldoutCard(score: game),
          ],
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  icon: Icons.local_fire_department_outlined,
                  tone: DepthTone.apricot,
                  value: '${streak.current}',
                  label: streak.current == 1 ? 'day streak' : 'day streak',
                  onTap: () => go(context, '/streak'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StatTile(
                  icon: tier.icon,
                  tone: DepthTone.violet,
                  value: tier.name,
                  label: next == null
                      ? 'Top tier'
                      : '${next.minPoints - p.points} to ${next.name}',
                  onTap: () => go(context, '/profile'),
                ),
              ),
            ],
          ),
          if (a.debrief != null) ...[
            const SizedBox(height: 26),
            SectionHeading('Beyond the verdict'),
            const SizedBox(height: 10),
            Text(a.debrief!, style: const TextStyle(height: 1.7)),
          ],
          const SizedBox(height: 18),
          Center(
            child: TextButton(
              onPressed: () => home(context),
              child: const Text('Back to the lobby'),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Future<void> _share(
    BuildContext context,
    SoloResultArgs a,
    Decision vote,
    CaseSplit split,
    int streak,
  ) async {
    final text = shareText(
      title: a.title,
      vote: vote,
      split: split,
      category: a.category,
      streak: streak,
      mini: a.mode == 'mini',
    );
    try {
      await Share.share(text, subject: 'My Live Jury verdict');
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
      if (context.mounted) toast(context, 'Copied. Paste it anywhere.');
    }
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.tone,
    required this.value,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final DepthTone tone;
  final String value, label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => HoverLift(
    child: Material(
      color: JColors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              DepthIcon(icon, tone: tone, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      label,
                      maxLines: 2,
                      style: const TextStyle(
                        color: JColors.muted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// How a Read the room guess compared with the vote.
class _GuessCard extends StatelessWidget {
  const _GuessCard(this.g, {required this.verdict});
  final GuessResult g;
  final String verdict;
  @override
  Widget build(BuildContext context) {
    final headline = !g.scored
        ? 'Too few votes to score yet.'
        : g.off <= 5
        ? 'You read the room.'
        : g.off <= 15
        ? 'Close.'
        : 'The room surprised you.';
    return Panel(
      child: Row(
        children: [
          const DepthIcon(
            Icons.groups_2_outlined,
            tone: DepthTone.glow,
            size: 40,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Eyebrow('Read the room'),
                const SizedBox(height: 4),
                Text(headline, style: JType.display(19)),
                const SizedBox(height: 4),
                Text(
                  'You guessed ${g.guess}%. ${g.actual}% had said $verdict '
                  'when you voted.',
                  style: const TextStyle(color: JColors.muted, fontSize: 13),
                ),
              ],
            ),
          ),
          if (g.bonus > 0) ...[
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: JColors.accent,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '+${g.bonus}',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                  color: JColors.ink,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
