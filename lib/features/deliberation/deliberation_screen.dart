import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/models/models.dart';
import '../../core/models/play.dart';
import '../../core/state/jury_controller.dart';
import '../../design/tokens.dart';
import '../../design/widgets/emblem.dart';
import '../../design/widgets/jury_widgets.dart';
import '../../design/widgets/motion.dart';

class DeliberationScreen extends StatefulWidget {
  const DeliberationScreen({super.key});
  @override
  State<DeliberationScreen> createState() => _DeliberationScreenState();
}

class _DeliberationScreenState extends State<DeliberationScreen> {
  TextEditingController? _text;
  final _scroll = ScrollController();
  int _marker = -1;

  /// Messages already on screen when it opened arrive without animation;
  /// only new ones slide in.
  Set<String>? _seen;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = JuryScope.of(context);
    _text ??= TextEditingController(text: s.chatDraft);
    _seen ??= {for (final m in s.room!.messages) m.id};
    final marker = s.room!.messages.length * 16 + s.typing.length;
    if (_marker != marker) {
      _marker = marker;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) {
          if (MediaQuery.disableAnimationsOf(context)) {
            _scroll.jumpTo(_scroll.position.maxScrollExtent);
          } else {
            _scroll.animateTo(
              _scroll.position.maxScrollExtent,
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
            );
          }
        }
      });
    }
  }

  @override
  void dispose() {
    _text?.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _evidence(BuildContext context) async {
    final s = JuryScope.of(context);
    final exhibit = await showModalBottomSheet<Exhibit>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Bring the evidence in.', style: JType.display(30)),
              const SizedBox(height: 8),
              const Text(
                'Attach an exhibit to your next message.',
                style: TextStyle(color: JColors.muted, fontSize: 13),
              ),
              const SizedBox(height: 12),
              for (final e in s.currentCase.evidence)
                InfoRow(
                  icon: evidenceIcon(e.kind),
                  title: '${e.id} · ${e.title}',
                  subtitle: e.kind.name,
                  onTap: () => Navigator.pop(ctx, e),
                ),
            ],
          ),
        ),
      ),
    );
    if (exhibit != null) s.attach(exhibit.id);
  }

  /// Reactions, reply, report and mute for one message.
  Future<void> _actions(BuildContext context, RoomMessage m) async {
    final s = JuryScope.of(context);
    final mine = m.senderId == s.player!.id;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(mine ? 'Your message' : m.name, style: JType.display(24)),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final r in Reaction.values)
                    FilterChip(
                      selected: m.mine == r,
                      avatar: Icon(reactionIcon(r), size: 16),
                      label: Text(reactionLabel(r)),
                      onSelected: (_) => Navigator.pop(ctx, 'react:${r.name}'),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.reply_rounded),
                title: const Text('Reply'),
                onTap: () => Navigator.pop(ctx, 'reply'),
              ),
              if (!mine) ...[
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.flag_outlined),
                  title: const Text('Report message'),
                  onTap: () => Navigator.pop(ctx, 'report'),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.volume_off_outlined),
                  title: const Text('Mute juror'),
                  onTap: () => Navigator.pop(ctx, 'mute'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    if (choice == null || !context.mounted) return;
    if (choice.startsWith('react:')) {
      final r = Reaction.values.byName(choice.substring(6));
      await s.react(m.id, m.mine == r ? null : r);
    } else if (choice == 'reply') {
      s.replyTo(m.id);
    } else if (choice == 'mute') {
      s.toggleMute(m.senderId);
    } else if (choice == 'report' && await s.report(m.id) && context.mounted) {
      toast(
        context,
        s.isDemo
            ? 'Demo report recorded. No moderator is contacted.'
            : 'Report submitted for review.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = JuryScope.of(context);
    final r = s.room!;
    final active = r.stage == RoundStage.deliberation;
    final keyboardOpen =
        MediaQuery.viewInsetsOf(context).bottom > 0 ||
        MediaQuery.textScalerOf(context).scale(16) > 20;
    final visible = r.messages
        .where((m) => !s.mutedJurors.contains(m.senderId))
        .toList();
    final typing = [
      for (final j in r.jurors)
        if (s.typing.contains(j.id) && !s.mutedJurors.contains(j.id)) j,
    ];
    final expanded = JSpace.isExpanded(context);
    final replying = r.messages.where((m) => m.id == s.replyingTo).firstOrNull;
    final lastSpeaker = visible.where((m) => !m.system).lastOrNull?.senderId;
    return JuryPage(
      title: 'The deliberation',
      eyebrow: 'Room ${r.code}',
      scroll: false,
      wide: expanded,
      wideActions: true,
      actions: [
        // The desktop layout shows the roster permanently, so the sheet that
        // opens it is only offered on touch widths.
        if (!expanded)
          IconButton(
            tooltip: 'Jurors and room guidelines',
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              showDragHandle: true,
              isScrollControlled: true,
              builder: (ctx) => StatefulBuilder(
                builder: (ctx, setSheetState) => SafeArea(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                    child: _Roster(
                      size: 32,
                      onMute: (id) {
                        s.toggleMute(id);
                        setSheetState(() {});
                      },
                    ),
                  ),
                ),
              ),
            ),
            icon: const Icon(Icons.group_outlined),
          ),
      ],
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (replying != null)
            _ComposerChip(
              icon: Icons.reply_rounded,
              label:
                  'Replying to ${replying.senderId == s.player!.id ? 'yourself' : replying.name.split(' ').first} · ${replying.body}',
              tooltip: 'Cancel reply',
              onClear: () => s.replyTo(null),
            ),
          if (s.attachedExhibit != null)
            _ComposerChip(
              icon: Icons.attach_file,
              label:
                  '${s.attachedExhibit} · ${s.currentCase.evidence.firstWhere((e) => e.id == s.attachedExhibit).title}',
              tooltip: 'Remove evidence reference',
              onClear: () => s.attach(null),
            ),
          if (active)
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                IconButton(
                  tooltip: 'Attach evidence',
                  onPressed: () => _evidence(context),
                  style: IconButton.styleFrom(
                    backgroundColor: JColors.secondary,
                  ),
                  icon: const Icon(Icons.add_rounded),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    key: const Key('chat-input'),
                    controller: _text,
                    onChanged: (v) {
                      s.chatDraft = v;
                      s.noteTyping();
                    },
                    minLines: 1,
                    maxLines: 4,
                    maxLength: 2000,
                    decoration: const InputDecoration(
                      hintText: 'Make your case…',
                      counterText: '',
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                    ),
                    textCapitalization: TextCapitalization.sentences,
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: 'Send message',
                  onPressed: s.busy
                      ? null
                      : () async {
                          if (_text!.text.trim().isEmpty) {
                            toast(context, 'Write a thought before sending.');
                            return;
                          }
                          s.chatDraft = _text!.text;
                          if (await s.sendMessage() && mounted) _text!.clear();
                        },
                  icon: s.busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: JColors.surface,
                          ),
                        )
                      : const Icon(Icons.arrow_upward_rounded),
                ),
              ],
            ),
          const SizedBox(height: 10),
          if (active && (s.isDemo || r.hostId == s.player!.id))
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: s.busy
                    ? null
                    : () async {
                        final ready = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: Text(
                              'Ready to make the final call?',
                              style: JType.display(28),
                            ),
                            content: const Text(
                              'Opening final voting closes the discussion for every juror. Each person must submit a choice and a reason.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('Keep discussing'),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.pop(ctx, true),
                                child: const Text('Open voting'),
                              ),
                            ],
                          ),
                        );
                        if (ready == true &&
                            await s.beginFinal() &&
                            context.mounted) {
                          go(context, '/vote', replace: true);
                        }
                      },
                child: const Text('Move to final vote'),
              ),
            )
          else if (active)
            const Text(
              'The host will open final voting when the room is ready.',
              style: TextStyle(fontSize: 12, color: JColors.muted),
              textAlign: TextAlign.center,
            )
          else if (r.stage == RoundStage.briefing ||
              r.stage == RoundStage.initialVote)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'Waiting for every first impression. Discussion opens automatically when every ballot is sealed.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: JColors.muted,
                  fontSize: 13,
                  height: 1.6,
                ),
              ),
            )
          else
            PrimaryButton(
              'Continue to ${r.stage == RoundStage.complete ? 'verdict' : 'final vote'}',
              onPressed: () => go(
                context,
                r.stage == RoundStage.complete ? '/result' : '/vote',
                replace: true,
              ),
            ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 12),
                if (!keyboardOpen) const StageStrip(active: 2),
                if (!keyboardOpen)
                  _TableStrip(
                    jurors: r.jurors,
                    me: s.player!.id,
                    typing: s.typing,
                    speaking: lastSpeaker,
                  ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        s.isDemo
                            ? 'SIMULATED JURORS · VOTES ARE SEALED'
                            : 'LIVE DISCUSSION · VOTES ARE SEALED',
                        style: JType.caption.copyWith(
                          fontSize: 9,
                          color: JColors.muted,
                        ),
                      ),
                    ),
                    // Flexible so large text shrinks the link rather than
                    // pushing the row off screen.
                    Flexible(
                      child: TextButton(
                        onPressed: () => go(context, '/evidence'),
                        child: const Text(
                          'Case evidence',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Expanded(
                  child: ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.only(bottom: 18, top: 4),
                    itemCount: visible.length + typing.length,
                    itemBuilder: (context, index) {
                      if (index >= visible.length) {
                        final j = typing[index - visible.length];
                        return _TypingRow(juror: j);
                      }
                      final m = visible[index];
                      final previous = index == 0 ? null : visible[index - 1];
                      final grouped =
                          previous != null &&
                          !previous.system &&
                          !m.system &&
                          previous.senderId == m.senderId &&
                          m.note == null &&
                          m.replyTo == null;
                      final fresh = _seen!.add(m.id);
                      return Arrive(
                        animate: fresh,
                        child: m.system
                            ? _SystemNote(m)
                            : _MessageTile(
                                message: m,
                                grouped: grouped,
                                quoted: r.messages
                                    .where((q) => q.id == m.replyTo)
                                    .firstOrNull,
                                onActions: () => _actions(context, m),
                              ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          if (expanded) const SizedBox(width: 32),
          if (expanded)
            SizedBox(
              width: 300,
              child: ListView(
                padding: const EdgeInsets.only(top: 12, bottom: 18),
                children: [_Roster(size: 34, onMute: s.toggleMute)],
              ),
            ),
        ],
      ),
    );
  }
}

IconData reactionIcon(Reaction r) => switch (r) {
  Reaction.agree => Icons.thumb_up_alt_outlined,
  Reaction.point => Icons.lightbulb_outline_rounded,
  Reaction.evidence => Icons.find_in_page_outlined,
};

/// The persona's role, or what a real juror is in this room.
String jurorRole(JuryController s, Juror j) {
  if (j.id == s.player!.id) return 'You';
  final persona = personaForJuror(j.id);
  if (j.isDemo) return persona?.role ?? 'Simulated juror';
  return j.id == s.room?.hostId ? 'Host' : 'Juror';
}

class _Roster extends StatelessWidget {
  const _Roster({required this.size, required this.onMute});
  final double size;
  final void Function(String id) onMute;
  @override
  Widget build(BuildContext context) {
    final s = JuryScope.of(context);
    final r = s.room!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Around the table', style: JType.display(size > 33 ? 21 : 32)),
        const SizedBox(height: 8),
        Text(
          s.isDemo
              ? 'Simulated jurors, plus you. Each argues in their own way.'
              : 'Real jurors. Votes remain private.',
          style: const TextStyle(color: JColors.muted, fontSize: 13),
        ),
        const SizedBox(height: 12),
        for (final j in r.jurors)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: JurorEmblem(id: j.id, name: j.name, size: size),
            title: Text(
              j.name,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              personaForJuror(j.id) != null && j.isDemo
                  ? '${jurorRole(s, j)} · ${personaForJuror(j.id)!.blurb}'
                  : jurorRole(s, j),
              style: const TextStyle(fontSize: 12),
            ),
            trailing: j.id == s.player!.id
                ? null
                : IconButton(
                    tooltip: s.mutedJurors.contains(j.id)
                        ? 'Unmute ${j.name}'
                        : 'Mute ${j.name}',
                    onPressed: () => onMute(j.id),
                    icon: Icon(
                      s.mutedJurors.contains(j.id)
                          ? Icons.volume_off_outlined
                          : Icons.volume_up_outlined,
                    ),
                  ),
          ),
        const SizedBox(height: 16),
        const Panel(
          color: JColors.secondary,
          child: Text(
            'Challenge the argument, never the person. Avoid personal information. Hold a message to react, reply or report it. Muting hides a juror’s messages on this device.',
            style: TextStyle(fontSize: 13, height: 1.7),
          ),
        ),
      ],
    );
  }
}

/// Everyone at the table, with a ring around whoever is speaking or typing.
class _TableStrip extends StatelessWidget {
  const _TableStrip({
    required this.jurors,
    required this.me,
    required this.typing,
    required this.speaking,
  });
  final List<Juror> jurors;
  final String me;
  final Set<String> typing;
  final String? speaking;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      children: [
        for (final j in jurors)
          Expanded(
            child: Column(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    JurorEmblem(
                      id: j.id,
                      name: j.name,
                      size: 38,
                      active: typing.contains(j.id) || j.id == speaking,
                    ),
                    if (typing.contains(j.id))
                      Positioned(
                        right: -6,
                        bottom: -4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: JColors.ink,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            '…',
                            style: TextStyle(
                              color: JColors.accent,
                              fontSize: 10,
                              height: 1,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  j.id == me ? 'You' : j.name.split(' ').first,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    color: j.id == speaking || typing.contains(j.id)
                        ? JColors.ink
                        : JColors.muted,
                    fontWeight: j.id == speaking
                        ? FontWeight.w800
                        : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

class _SystemNote extends StatelessWidget {
  const _SystemNote(this.m);
  final RoomMessage m;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 22),
    child: Panel(
      color: JColors.secondary,
      padding: 16,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.lock_outline, size: 17),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              m.body,
              style: const TextStyle(fontSize: 12, height: 1.7),
            ),
          ),
        ],
      ),
    ),
  );
}

class _MessageTile extends StatelessWidget {
  const _MessageTile({
    required this.message,
    required this.grouped,
    required this.quoted,
    required this.onActions,
  });
  final RoomMessage message;
  final bool grouped;
  final RoomMessage? quoted;
  final VoidCallback onActions;
  @override
  Widget build(BuildContext context) {
    final s = JuryScope.of(context);
    final m = message;
    final mine = m.senderId == s.player!.id;
    final juror = s.room!.jurors.where((j) => j.id == m.senderId).firstOrNull;
    final persona = juror != null && juror.isDemo
        ? personaForJuror(juror.id)
        : null;
    final exhibit = s.currentCase.evidence
        .where((e) => e.id == m.exhibitId)
        .firstOrNull;
    final width = MediaQuery.sizeOf(context).width;
    final bubble = GestureDetector(
      onLongPress: onActions,
      child: Container(
        constraints: BoxConstraints(maxWidth: math.min(width * .78, 520)),
        padding: const EdgeInsets.fromLTRB(15, 13, 15, 13),
        decoration: BoxDecoration(
          color: mine ? JColors.ink : JColors.surface,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(mine || grouped ? 18 : 5),
            topRight: Radius.circular(mine && !grouped ? 5 : 18),
            bottomLeft: const Radius.circular(18),
            bottomRight: const Radius.circular(18),
          ),
          border: Border.all(
            color: mine
                ? JColors.raised
                : (m.note != null ? JColors.success : JColors.border),
            width: m.note != null ? 1.4 : 1,
          ),
          boxShadow: JDepth.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (quoted != null) _Quote(quoted!, dark: mine),
            if (exhibit != null)
              _Citation(
                exhibit: exhibit,
                dark: mine,
                onTap: () => go(context, '/exhibit', arguments: exhibit),
              ),
            Text(
              m.body,
              style: TextStyle(
                color: mine ? JColors.surface : JColors.ink,
                fontSize: 14,
                height: 1.6,
              ),
            ),
          ],
        ),
      ),
    );
    final reactions = m.reactions.entries.where((e) => e.value > 0).toList()
      ..sort((a, b) => a.key.index.compareTo(b.key.index));
    final body = Column(
      crossAxisAlignment: mine
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        if (!grouped)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: mine ? 'You' : m.name,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        if (persona != null)
                          TextSpan(
                            text: '  ${persona.role}',
                            style: const TextStyle(color: JColors.muted),
                          ),
                      ],
                    ),
                    style: const TextStyle(fontSize: 12),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (!mine)
                  SizedBox(
                    height: 32,
                    width: 36,
                    child: IconButton(
                      tooltip: 'Message options',
                      padding: EdgeInsets.zero,
                      onPressed: onActions,
                      icon: const Icon(Icons.more_horiz, size: 18),
                    ),
                  ),
              ],
            ),
          ),
        if (m.note != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: StatusTag(m.note!, icon: Icons.sync_alt_rounded),
          ),
        bubble,
        if (reactions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final e in reactions)
                  _ReactionChip(
                    reaction: e.key,
                    count: e.value,
                    mine: m.mine == e.key,
                    onTap: () => s.react(m.id, m.mine == e.key ? null : e.key),
                  ),
              ],
            ),
          ),
      ],
    );
    return Padding(
      padding: EdgeInsets.only(top: grouped ? 0 : 8, bottom: 12),
      child: mine
          ? Align(alignment: Alignment.centerRight, child: body)
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 40,
                  child: grouped
                      ? null
                      : Align(
                          alignment: Alignment.topLeft,
                          child: JurorEmblem(
                            id: m.senderId,
                            name: m.name,
                            size: 32,
                          ),
                        ),
                ),
                Expanded(child: body),
              ],
            ),
    );
  }
}

class _Quote extends StatelessWidget {
  const _Quote(this.q, {required this.dark});
  final RoomMessage q;
  final bool dark;
  @override
  Widget build(BuildContext context) {
    final s = JuryScope.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
      decoration: BoxDecoration(
        color: dark ? JColors.raised : JColors.secondary,
        borderRadius: BorderRadius.circular(10),
        border: Border(
          left: BorderSide(color: emblemFor(q.senderId).tone.dark, width: 3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            q.senderId == s.player!.id ? 'You' : q.name,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: dark ? JColors.accent : JColors.ink,
            ),
          ),
          Text(
            q.body,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              height: 1.4,
              color: dark ? JColors.onDarkMuted : JColors.muted,
            ),
          ),
        ],
      ),
    );
  }
}

/// An exhibit cited in a message: a small card that opens it.
class _Citation extends StatelessWidget {
  const _Citation({
    required this.exhibit,
    required this.dark,
    required this.onTap,
  });
  final Exhibit exhibit;
  final bool dark;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Material(
      color: dark ? JColors.raised : JColors.secondary,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 7, 12, 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              DepthIcon(
                evidenceIcon(exhibit.kind),
                tone: evidenceTone(exhibit.kind),
                size: 28,
                tilt: false,
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${exhibit.id} · ${exhibit.title}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: dark ? JColors.surface : JColors.ink,
                      ),
                    ),
                    Text(
                      'View exhibit',
                      style: TextStyle(
                        fontSize: 10,
                        color: dark ? JColors.accent : JColors.brand,
                        fontWeight: FontWeight.w700,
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

class _ReactionChip extends StatelessWidget {
  const _ReactionChip({
    required this.reaction,
    required this.count,
    required this.mine,
    required this.onTap,
  });
  final Reaction reaction;
  final int count;
  final bool mine;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: mine,
    label: '${reactionLabel(reaction)}, $count',
    child: Material(
      color: mine ? JColors.ink : JColors.surface,
      shape: StadiumBorder(
        side: BorderSide(color: mine ? JColors.ink : JColors.border),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                reactionIcon(reaction),
                size: 13,
                color: mine ? JColors.accent : JColors.ink,
              ),
              const SizedBox(width: 4),
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: mine ? JColors.surface : JColors.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// “Maya is typing”, with three dots that rise in turn.
class _TypingRow extends StatelessWidget {
  const _TypingRow({required this.juror});
  final Juror juror;
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    label: '${juror.name} is typing',
    child: Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 12),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            child: Align(
              alignment: Alignment.centerLeft,
              child: JurorEmblem(
                id: juror.id,
                name: juror.name,
                size: 32,
                active: true,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: JColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: JColors.border),
            ),
            child: const TypingDots(),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              '${juror.name.split(' ').first} is typing',
              style: const TextStyle(fontSize: 11, color: JColors.muted),
            ),
          ),
        ],
      ),
    ),
  );
}

class _ComposerChip extends StatelessWidget {
  const _ComposerChip({
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.onClear,
  });
  final IconData icon;
  final String label, tooltip;
  final VoidCallback onClear;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Container(
      padding: const EdgeInsets.only(left: 12),
      decoration: BoxDecoration(
        color: JColors.secondary,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
          IconButton(
            tooltip: tooltip,
            onPressed: onClear,
            icon: const Icon(Icons.close, size: 16),
          ),
        ],
      ),
    ),
  );
}
