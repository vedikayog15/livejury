import 'package:flutter/material.dart';
import '../../core/models/models.dart';
import '../../core/models/progress.dart';
import '../../core/state/jury_controller.dart';
import '../../design/tokens.dart';
import '../../design/widgets/jury_widgets.dart';
import '../../design/widgets/verdict_card.dart';
import '../../design/widgets/verdict_reveal.dart';

class ResultScreen extends StatelessWidget {
  const ResultScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = JuryScope.of(context);
    final r = s.room!;
    final c = s.currentCase;
    if (r.stage != RoundStage.complete || r.responsibleCount == null) {
      return JuryPage(
        title: 'The verdict',
        child: EmptyState(
          title: 'The room is still deciding.',
          body: 'Results stay sealed until every final ballot is received.',
          action: PrimaryButton(
            'Return to the room',
            onPressed: () => go(context, s.resumeRoute, replace: true),
          ),
        ),
      );
    }
    final yes = r.responsibleCount!;
    final total = r.jurors.length;
    final no = total - yes;
    final tied = yes == no;
    final outcome = tied
        ? 'A hung jury.'
        : c.label(yes > no ? Decision.responsible : Decision.notResponsible);
    final records = s.player!.history.where((h) => h.roomId == r.id);
    final record = records.isEmpty ? null : records.first;
    final expanded = JSpace.isExpanded(context);
    final action = PrimaryButton(
      'Return to the lobby',
      onPressed: () => home(context),
    );
    return JuryPage(
      title: 'The room has spoken',
      eyebrow: 'Case ${c.number} · closed',
      bottom: expanded ? null : action,
      wide: expanded,
      scroll: !expanded,
      child: expanded
          ? SplitLayout(
              main: [
                const SizedBox(height: 10),
                _verdict(c, yes, no, tied, outcome),
                const SizedBox(height: 18),
                _EveryoneSplit(
                  caseId: c.id,
                  category: c.category,
                  yours: r.finalDecision,
                ),
                const SizedBox(height: 28),
                ..._contribution(r, c, record),
              ],
              aside: [
                ..._debrief(c),
                const SizedBox(height: 26),
                _reasoning(r, c),
                const SizedBox(height: 24),
                ..._journal(context, s),
                const SizedBox(height: 28),
                action,
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 18),
                _verdict(c, yes, no, tied, outcome),
                const SizedBox(height: 18),
                _EveryoneSplit(
                  caseId: c.id,
                  category: c.category,
                  yours: r.finalDecision,
                ),
                const SizedBox(height: 28),
                ..._contribution(r, c, record),
                const SizedBox(height: 28),
                ..._debrief(c),
                const SizedBox(height: 26),
                _reasoning(r, c),
                const SizedBox(height: 24),
                ..._journal(context, s),
              ],
            ),
    );
  }

  Widget _verdict(
    CaseFile c,
    int yes,
    int no,
    bool tied,
    String outcome,
  ) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(26),
    decoration: BoxDecoration(
      color: JColors.ink,
      borderRadius: BorderRadius.circular(26),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const StatusTag(
          'FINAL VERDICT',
          dark: true,
          icon: Icons.lock_open_outlined,
        ),
        const SizedBox(height: 26),
        Text(outcome, style: JType.display(43, JColors.surface)),
        const SizedBox(height: 12),
        Text(
          tied
              ? 'Two equally held views. An honest disagreement.'
              : 'A shared decision, reached one perspective at a time.',
          style: const TextStyle(
            color: JColors.onDarkMuted,
            fontSize: 13,
            height: 1.7,
          ),
        ),
        const SizedBox(height: 28),
        Row(
          children: [
            for (var i = 0; i < yes + no; i++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 5),
                  child: Container(
                    height: 34,
                    decoration: BoxDecoration(
                      color: i < yes ? JColors.accent : JColors.secondary,
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Icon(
                      i < yes ? Icons.check_rounded : Icons.remove_rounded,
                      size: 16,
                      color: JColors.ink,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 20,
          runSpacing: 8,
          children: [
            Text(
              '$yes ${c.label(Decision.responsible)}',
              style: const TextStyle(
                color: JColors.accent,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              '$no ${c.label(Decision.notResponsible)}',
              style: const TextStyle(
                color: JColors.secondary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          '${tied ? 50 : ((yes > no ? yes : no) / (yes + no) * 100).round()}% consensus · ${yes + no} anonymous ballots',
          style: const TextStyle(color: JColors.onDarkMuted, fontSize: 11),
        ),
      ],
    ),
  );

  List<Widget> _contribution(JuryRound r, CaseFile c, CaseRecord? record) => [
    SectionHeading('Your contribution'),
    const SizedBox(height: 16),
    Panel(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('+${record?.points ?? 0}', style: JType.display(44)),
                const Text(
                  'points earned',
                  style: TextStyle(color: JColors.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          Container(width: 1, height: 66, color: JColors.border),
          const SizedBox(width: 24),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${r.reviewed.length}/${c.evidence.length}',
                  style: JType.display(36),
                ),
                const Text(
                  'exhibits examined',
                  style: TextStyle(color: JColors.muted, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
    if (record != null && (record.swayed > 0 || record.nods > 0)) ...[
      const SizedBox(height: 14),
      _Persuasion(swayed: record.swayed, nods: record.nods),
    ],
    const SizedBox(height: 14),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if ((record?.swayed ?? 0) > 0)
          const StatusTag('SWAYED THE ROOM', icon: Icons.forum_outlined),
        if (r.reviewed.length == c.evidence.length)
          const StatusTag('CLOSE READER', icon: Icons.auto_stories_outlined),
        if ((record?.citations ?? 0) > 0)
          const StatusTag('EVIDENCE ADVOCATE', icon: Icons.attach_file),
        if (record?.changedMind ?? false)
          const StatusTag('OPEN MIND', icon: Icons.psychology_outlined),
      ],
    ),
    const SizedBox(height: 14),
    const Text(
      '60 participation points + 10 per reviewed exhibit + 20 for citing '
      'evidence + 15 for each juror you bring round (up to 3) + 2 for each '
      'agree or good point on your messages (up to 5). Agreement with the '
      'majority earns no extra points.',
      style: TextStyle(color: JColors.muted, fontSize: 12, height: 1.7),
    ),
  ];

  List<Widget> _debrief(CaseFile c) => [
    SectionHeading('Beyond the verdict'),
    const SizedBox(height: 14),
    Text(c.debrief, style: const TextStyle(height: 1.8, fontSize: 15)),
  ];

  Widget _reasoning(JuryRound r, CaseFile c) => Panel(
    color: JColors.secondary,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Eyebrow('Your final reasoning'),
        const SizedBox(height: 14),
        Text(r.reason, style: const TextStyle(fontSize: 14, height: 1.7)),
        const SizedBox(height: 16),
        Text(
          'Your call: ${c.label(r.finalDecision!)}',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
        ),
      ],
    ),
  );

  List<Widget> _journal(BuildContext context, JuryController s) => [
    if (s.room?.finalDecision != null && s.room?.responsibleCount != null) ...[
      OutlinedButton.icon(
        key: const Key('share-room-verdict'),
        onPressed: () => _share(context, s),
        icon: const Icon(Icons.ios_share_rounded, size: 18),
        label: const Text('Share your verdict'),
      ),
      const SizedBox(height: 10),
    ],
    OutlinedButton(
      onPressed: () => go(context, '/history'),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.auto_stories_outlined, size: 18),
          SizedBox(width: 10),
          Flexible(child: Text('View your case journal')),
        ],
      ),
    ),
    if (s.isDemo) ...[
      const SizedBox(height: 18),
      const Text(
        'Demo result: scripted ballots plus your real choice. Your reasoning and points are saved on this device.',
        style: TextStyle(color: JColors.muted, fontSize: 11, height: 1.6),
      ),
    ],
  ];
}

void _share(BuildContext context, JuryController s) {
  final r = s.room!, c = s.currentCase;
  final yes = r.responsibleCount!;
  final split = CaseSplit(
    responsible: yes,
    notResponsible: r.jurors.length - yes,
  );
  final record = s.player!.history.where((h) => h.roomId == r.id).firstOrNull;
  shareVerdict(
    context,
    data: VerdictCardData(
      title: c.title,
      category: c.category,
      vote: r.finalDecision!,
      split: split,
      kind: 'Live jury',
      streak: s.streak.current,
      swayed: record?.swayed ?? 0,
    ),
    text: shareText(
      title: c.title,
      vote: r.finalDecision!,
      split: split,
      category: c.category,
      streak: s.streak.current,
    ),
  );
}

/// Who this juror moved: counts only, never names, so ballots stay private.
class _Persuasion extends StatelessWidget {
  const _Persuasion({required this.swayed, required this.nods});
  final int swayed, nods;
  @override
  Widget build(BuildContext context) => Panel(
    key: const Key('persuasion'),
    color: JColors.ink,
    child: Row(
      children: [
        const DepthIcon(
          Icons.record_voice_over_outlined,
          tone: DepthTone.apricot,
          size: 48,
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                swayed == 0
                    ? 'Your points landed.'
                    : swayed == 1
                    ? 'You brought a juror round.'
                    : 'You brought $swayed jurors round.',
                style: JType.display(21, JColors.surface),
              ),
              const SizedBox(height: 6),
              Text(
                [
                  if (swayed > 0)
                    'They started on the other side, engaged with your '
                        'arguments, and ended on yours.',
                  if (nods == 1)
                    'A juror marked one of your messages agree or good point.',
                  if (nods > 1)
                    'Jurors marked your messages agree or good point $nods '
                        'times.',
                ].join(' '),
                style: const TextStyle(
                  color: JColors.onDarkMuted,
                  fontSize: 12,
                  height: 1.6,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Beyond this room: how every juror who has decided this case voted.
class _EveryoneSplit extends StatefulWidget {
  const _EveryoneSplit({
    required this.caseId,
    required this.category,
    required this.yours,
  });
  final String caseId, category;
  final Decision? yours;
  @override
  State<_EveryoneSplit> createState() => _EveryoneSplitState();
}

class _EveryoneSplitState extends State<_EveryoneSplit> {
  CaseSplit? _split;
  bool _asked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_asked) return;
    _asked = true;
    JuryScope.of(context).loadSplit(widget.caseId).then((v) {
      if (mounted) setState(() => _split = v);
    });
  }

  @override
  Widget build(BuildContext context) => _split == null || _split!.total == 0
      ? const SizedBox.shrink()
      : Panel(
          child: VerdictReveal(
            split: _split!,
            category: widget.category,
            yours: widget.yours,
            title: 'Every juror on this case',
          ),
        );
}
