import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/models/models.dart';
import '../../core/models/play.dart';
import '../../core/state/jury_controller.dart';
import '../../design/tokens.dart';
import '../../design/widgets/chamber_art.dart';
import '../../design/widgets/emblem.dart';
import '../../design/widgets/jury_widgets.dart';

class RoomScreen extends StatelessWidget {
  const RoomScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = JuryScope.of(context);
    final r = s.room!;
    // A jury can sit with four; up to six can join while the host waits.
    final ready = r.jurors.length >= 4;
    return JuryPage(
      title: r.isPrivate ? 'Private jury room' : 'Finding your jury',
      actions: [
        IconButton(
          tooltip: 'Refresh room',
          onPressed: s.busy ? null : s.refresh,
          icon: const Icon(Icons.refresh, color: JColors.ink),
        ),
      ],
      bottom: JSpace.isExpanded(context) ? null : _action(context, s, r, ready),
      wide: JSpace.isExpanded(context),
      scroll: !JSpace.isExpanded(context),
      child: JSpace.isExpanded(context)
          ? SplitLayout(
              mainFlex: 5,
              asideFlex: 4,
              main: [
                const SizedBox(height: 10),
                ..._heading(s, ready),
                const SizedBox(height: 20),
                const ScenePhoto(
                  'scene-deliberation',
                  height: 250,
                  framed: true,
                ),
                const SizedBox(height: 16),
                _status(r, ready),
              ],
              aside: [
                const Eyebrow('Around the table'),
                const SizedBox(height: 14),
                _seats(s, r),
                const SizedBox(height: 24),
                _roomCode(context, r),
                const SizedBox(height: 20),
                _onTable(s),
                const SizedBox(height: 28),
                _action(context, s, r, ready),
              ],
            )
          : _narrow(context, s, r, ready),
    );
  }

  Widget _action(
    BuildContext context,
    JuryController s,
    JuryRound r,
    bool ready,
  ) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PrimaryButton(
        r.stage != RoundStage.waiting
            ? 'Enter the case'
            : ready
            ? (r.hostId == s.player!.id
                  ? 'Open the case file'
                  : 'Waiting for the host')
            : 'Finding ${4 - r.jurors.length} more '
                  '${4 - r.jurors.length == 1 ? 'juror' : 'jurors'}',
        citron: true,
        loading: s.busy,
        onPressed: r.stage != RoundStage.waiting
            ? () => go(context, s.resumeRoute, replace: true)
            : ready && r.hostId == s.player!.id
            ? () async {
                if (await s.startCase() && context.mounted) {
                  go(context, '/case', replace: true);
                }
              }
            : null,
      ),
      TextButton(
        onPressed: () async {
          if (await confirmAction(
                context,
                title: 'Leave this room?',
                body: s.isDemo
                    ? 'Your completed cases stay in your journal. This unfinished round will be discarded.'
                    : 'During a case, leaving cancels the round for all jurors. A waiting room can continue without you.',
                confirm: 'Leave room',
              ) &&
              context.mounted &&
              await s.leave() &&
              context.mounted) {
            home(context);
          }
        },
        style: TextButton.styleFrom(foregroundColor: JColors.muted),
        child: const Text('Leave room'),
      ),
    ],
  );

  List<Widget> _heading(JuryController s, bool ready) => [
    Eyebrow(s.isDemo ? 'Simulated room · local demo' : 'Live room'),
    const SizedBox(height: 14),
    Text(
      ready ? 'The room\nis yours.' : 'Different minds.\nComing together.',
      style: JType.display(41, JColors.ink),
    ),
  ];

  Widget _narrow(
    BuildContext context,
    JuryController s,
    JuryRound r,
    bool ready,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: 22),
      ..._heading(s, ready),
      const SizedBox(height: 20),
      const ScenePhoto('scene-deliberation', height: 240, framed: true),
      const SizedBox(height: 16),
      _status(r, ready),
      const SizedBox(height: 20),
      _seats(s, r),
      const SizedBox(height: 24),
      _roomCode(context, r),
      const SizedBox(height: 20),
      _onTable(s),
    ],
  );

  Widget _status(JuryRound r, bool ready) => Semantics(
    liveRegion: true,
    child: Row(
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: const BoxDecoration(
            color: JColors.brand,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            '${r.jurors.length} jurors seated',
            style: const TextStyle(
              color: JColors.ink,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (!ready)
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              color: JColors.brand,
              strokeWidth: 1.5,
            ),
          ),
      ],
    ),
  );

  Widget _seats(JuryController s, JuryRound r) => LayoutBuilder(
    builder: (context, constraints) => Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (var i = 0; i < 6; i++)
          SizedBox(
            width: (constraints.maxWidth - 20) / 3,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 16),
              decoration: BoxDecoration(
                color: JColors.surface,
                border: Border.all(color: JColors.border),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  if (i < r.jurors.length)
                    JurorEmblem(
                      id: r.jurors[i].id,
                      name: r.jurors[i].name,
                      size: 42,
                    )
                  else
                    const SizedBox(
                      width: 42,
                      height: 42,
                      child: Icon(
                        Icons.person_add_alt_1_outlined,
                        color: JColors.muted,
                        size: 22,
                      ),
                    ),
                  const SizedBox(height: 10),
                  Text(
                    i < r.jurors.length
                        ? (r.jurors[i].id == s.player!.id
                              ? 'You'
                              : r.jurors[i].name.split(' ').first)
                        : 'Open seat',
                    style: const TextStyle(
                      color: JColors.ink,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    i < r.jurors.length
                        ? (r.jurors[i].isDemo
                              ? (personaForJuror(r.jurors[i].id)?.role ??
                                    'Simulated')
                              : r.jurors[i].id == r.hostId
                              ? 'Host'
                              : 'Juror')
                        : 'Joining…',
                    style: const TextStyle(color: JColors.muted, fontSize: 10),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );

  Widget _roomCode(BuildContext context, JuryRound r) => Container(
    padding: const EdgeInsets.fromLTRB(18, 12, 8, 12),
    decoration: BoxDecoration(
      border: Border.all(color: JColors.border),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Eyebrow('Room code'),
              const SizedBox(height: 5),
              Text(
                r.code,
                style: const TextStyle(
                  color: JColors.brand,
                  fontSize: 23,
                  letterSpacing: 5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Copy room code',
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: r.code));
            if (context.mounted) {
              toast(context, 'Room code copied: ${r.code}');
            }
          },
          icon: const Icon(Icons.copy_rounded, color: JColors.ink, size: 20),
        ),
      ],
    ),
  );

  Widget _onTable(JuryController s) => Text(
    'On the table: ${s.currentCase.title}',
    style: const TextStyle(color: JColors.muted, fontSize: 13),
  );
}
