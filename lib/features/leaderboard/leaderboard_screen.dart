import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/models/models.dart';
import '../../core/models/progress.dart';
import '../../core/state/jury_controller.dart';
import '../../design/tokens.dart';
import '../../design/widgets/jury_widgets.dart';

class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key});
  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  /// 0: everyone, 1: your leagues.
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) JuryScope.of(context).loadRankings();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = JuryScope.of(context);
    return JuryPage(
      title: 'The considered company',
      back: false,
      tab: 3,
      actions: [
        IconButton(
          tooltip: 'Refresh rankings',
          onPressed: s.busy ? null : s.loadRankings,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
      wide: JSpace.isExpanded(context),
      child: JSpace.isExpanded(context)
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 14),
                      ..._intro(s),
                      const SizedBox(height: 24),
                      _note(),
                    ],
                  ),
                ),
                const SizedBox(width: 40),
                Expanded(
                  flex: 6,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 20),
                      _tabs(s),
                      const SizedBox(height: 18),
                      ...(_tab == 0 ? _rankings(s) : _leagues(s)),
                    ],
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 28),
                ..._intro(s),
                const SizedBox(height: 24),
                _tabs(s),
                const SizedBox(height: 18),
                ...(_tab == 0 ? _rankings(s) : _leagues(s)),
                const SizedBox(height: 24),
                _note(),
              ],
            ),
    );
  }

  List<Widget> _intro(JuryController s) => [
    const Eyebrow('A place for thoughtful minds'),
    const SizedBox(height: 14),
    Text('Good judgment\nis a practice.', style: JType.display(40)),
    const SizedBox(height: 16),
    const Text(
      'A little recognition for showing up, looking closer, and making the conversation better.',
      style: TextStyle(color: JColors.muted, height: 1.7),
    ),
    const SizedBox(height: 24),
    StatusTag(
      s.isDemo ? 'SAMPLE RANKINGS + YOUR SCORE' : 'ALL-TIME PARTICIPATION',
    ),
  ];

  List<Widget> _rankings(JuryController s) => [
    if (s.busy)
      const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: LinearProgressIndicator(),
      ),
    if (!s.busy && s.leaders.isEmpty)
      const EmptyState(
        title: 'The first seat is open.',
        body: 'Complete a case to start the community rankings.',
        icon: Icons.leaderboard_outlined,
      ),
    for (final (i, entry) in s.leaders.indexed)
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Panel(
          color: i == 0 ? JColors.ink : JColors.surface,
          padding: 18,
          child: Row(
            children: [
              SizedBox(
                width: 26,
                child: Text(
                  '${i + 1}'.padLeft(2, '0'),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: i == 0 ? JColors.accent : JColors.muted,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Avatar(entry.name, index: i, size: 38),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.name,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: i == 0 ? JColors.surface : JColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${entry.cases} cases · ${tierFor(entry.points).name}',
                      style: TextStyle(
                        fontSize: 11,
                        color: i == 0 ? JColors.onDarkMuted : JColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${entry.points}',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: i == 0 ? JColors.accent : JColors.ink,
                ),
              ),
            ],
          ),
        ),
      ),
  ];

  Widget _tabs(JuryController s) => SegmentedButton<int>(
    segments: const [
      ButtonSegment(
        value: 0,
        label: Text('Everyone'),
        icon: Icon(Icons.public_rounded),
      ),
      ButtonSegment(
        value: 1,
        label: Text('Leagues'),
        icon: Icon(Icons.groups_2_outlined),
      ),
    ],
    selected: {_tab},
    onSelectionChanged: (v) {
      setState(() => _tab = v.first);
      if (_tab == 1) s.loadLeagues();
    },
  );

  List<Widget> _leagues(JuryController s) => [
    Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: s.busy ? null : () => _create(s),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Create'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: s.busy ? null : () => _join(s),
            icon: const Icon(Icons.dialpad_rounded),
            label: const Text('Join'),
          ),
        ),
      ],
    ),
    const SizedBox(height: 18),
    if (s.myLeagues.isEmpty)
      const EmptyState(
        title: 'Better with friends.',
        body:
            'Create a league, share its six-character code, and see who thinks hardest each week.',
        icon: Icons.groups_2_outlined,
      ),
    for (final league in s.myLeagues)
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const DepthIcon(
                    Icons.groups_2_outlined,
                    tone: DepthTone.violet,
                    size: 42,
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(league.name, style: JType.display(22))),
                  PopupMenuButton<String>(
                    tooltip: 'League options',
                    onSelected: (v) async {
                      if (v == 'copy') {
                        await Clipboard.setData(
                          ClipboardData(text: league.code),
                        );
                        if (mounted) {
                          toast(context, 'Code ${league.code} copied.');
                        }
                      } else if (await confirmAction(
                            context,
                            title: 'Leave ${league.name}?',
                            body: 'You can rejoin later with the code.',
                            confirm: 'Leave league',
                          ) &&
                          mounted) {
                        await s.leaveLeague(league.id);
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'copy', child: Text('Copy code')),
                      PopupMenuItem(
                        value: 'leave',
                        child: Text('Leave league'),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Code ${league.code} · last 7 days',
                style: const TextStyle(color: JColors.muted, fontSize: 12),
              ),
              const SizedBox(height: 12),
              for (final (i, row) in league.standings.indexed)
                _standing(i, row),
            ],
          ),
        ),
      ),
  ];

  Widget _standing(int i, LeagueStanding row) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        SizedBox(
          width: 24,
          child: Text(
            '${i + 1}',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: i == 0 ? JColors.brand : JColors.muted,
            ),
          ),
        ),
        Avatar(row.name, index: i, size: 32),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            row.isYou ? '${row.name} (you)' : row.name,
            style: TextStyle(
              fontWeight: row.isYou ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '${row.weekPoints}',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            Text(
              tierFor(row.totalPoints).name,
              style: const TextStyle(color: JColors.muted, fontSize: 10),
            ),
          ],
        ),
      ],
    ),
  );

  Future<String?> _ask(String title, String label, {int? maxLength}) =>
      showDialog<String>(
        context: context,
        builder: (_) =>
            _AskDialog(title: title, label: label, maxLength: maxLength),
      );

  Future<void> _create(JuryController s) async {
    final name = await _ask('Name your league', 'League name', maxLength: 40);
    if (name == null || name.trim().isEmpty) return;
    final code = await s.createLeague(name);
    if (code != null && mounted) {
      await Clipboard.setData(ClipboardData(text: code));
      if (mounted) {
        toast(context, 'League created. Code $code copied to share.');
      }
    }
  }

  Future<void> _join(JuryController s) async {
    final code = await _ask(
      'Join a league',
      'Six-character code',
      maxLength: 6,
    );
    if (code == null || code.trim().isEmpty) return;
    if (await s.joinLeague(code) && mounted) toast(context, 'You’re in.');
  }

  Widget _note() => const Panel(
    color: JColors.secondary,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Eyebrow('Thoughtfulness over conformity'),
        SizedBox(height: 12),
        Text(
          'You earn points for reviewing evidence, contributing a reference, and explaining your final call. You never earn more for following the majority.',
          style: TextStyle(fontSize: 13, height: 1.7),
        ),
      ],
    ),
  );
}

/// Owns its text controller, so it is disposed only after the dialog's exit
/// animation has finished with it.
class _AskDialog extends StatefulWidget {
  const _AskDialog({required this.title, required this.label, this.maxLength});
  final String title, label;
  final int? maxLength;
  @override
  State<_AskDialog> createState() => _AskDialogState();
}

class _AskDialogState extends State<_AskDialog> {
  final _field = TextEditingController();

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title, style: JType.display(26)),
    content: TextField(
      controller: _field,
      autofocus: true,
      maxLength: widget.maxLength,
      decoration: InputDecoration(labelText: widget.label),
      onSubmitted: (v) => Navigator.pop(context, v),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _field.text),
        child: const Text('Continue'),
      ),
    ],
  );
}
