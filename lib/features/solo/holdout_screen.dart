import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/models/models.dart';
import '../../core/models/play.dart';
import '../../core/state/jury_controller.dart';
import '../../design/tokens.dart';
import '../../design/widgets/chamber_art.dart';
import '../../design/widgets/emblem.dart';
import '../../design/widgets/jury_widgets.dart';
import '../../design/widgets/motion.dart';
import 'solo_screens.dart';

/// The Holdout: make a call on a whole case, then hold it against five jurors
/// who see it the other way. Each raises one objection. The player answers it
/// with the line of evidence that settles it, or concedes it when it is fair.
class HoldoutScreen extends StatefulWidget {
  const HoldoutScreen({
    super.key,
    required this.file,
    required this.holdout,
    this.revisit = false,
  });
  final CaseFile file;
  final Holdout holdout;

  /// A second look at an earlier verdict, once late evidence has arrived.
  final bool revisit;
  @override
  State<HoldoutScreen> createState() => _HoldoutScreenState();
}

enum _Stage { brief, objections, verdict }

/// How one objection ended.
enum _Outcome {
  /// Answered with the line that settles it.
  answered,

  /// A fair point, honestly conceded.
  conceded,

  /// Answered with evidence that does not settle it.
  missed,

  /// An answerable point, given away.
  yielded,

  /// A fair point argued against anyway.
  overreached,

  /// Never raised: the room had stopped listening.
  unheard;

  bool get won => this == answered || this == conceded;
}

/// Weak answers the room forgives before it stops listening.
const _credibility = 3;

/// What a juror says when an answer does not move them.
const _unmoved = {
  'maya': 'That shows something, just not what I asked. I’m staying put.',
  'theo':
      'That doesn’t change the order of things for me. Still not convinced.',
  'imani': 'I hear you, but that isn’t an answer to my point.',
  'sam': 'If that’s the best answer, I’ll keep holding the other side.',
  'noor': 'That line doesn’t do the work you need it to. I’m unmoved.',
};

class _HoldoutScreenState extends State<HoldoutScreen> {
  final _opened = <String>{};
  final _reason = TextEditingController();
  final _outcomes = <_Outcome>[];
  final _missedLines = <String>{};
  _Stage _stage = _Stage.brief;
  Decision? _call, _final;
  int _at = 0, _credit = _credibility;
  int? _guess;
  bool _typing = false, _retried = false;
  String? _exhibit, _note;
  Timer? _timer;

  List<Challenge> get _challenges => widget.holdout.facing(_call!);
  Challenge get _current => _challenges[_at];
  bool get _decided => _outcomes.length > _at;

  @override
  void dispose() {
    _timer?.cancel();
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

  HoldoutScore get _score => HoldoutScore(
    persuaded: _outcomes.where((o) => o.won).length,
    jurors: _challenges.length,
    right: _outcomes.where((o) => o == _Outcome.answered).length,
    tried: _outcomes
        .where(
          (o) =>
              o == _Outcome.answered ||
              o == _Outcome.missed ||
              o == _Outcome.overreached,
        )
        .length,
    fair: _outcomes.contains(_Outcome.conceded),
    first: _call,
  );

  void _buzz(JuryController s, {bool strong = false}) {
    if (!(s.player?.haptics ?? false)) return;
    strong ? HapticFeedback.mediumImpact() : HapticFeedback.selectionClick();
  }

  void _begin(JuryController s) {
    setState(() {
      _stage = _Stage.objections;
      _final = _call;
    });
    _hear(s, 0);
  }

  /// Seats the next juror: a moment of typing, then their objection.
  void _hear(JuryController s, int i) {
    _timer?.cancel();
    final claim = _challenges[i].claim;
    final wait = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : s.talkPace * (.6 + (claim.length / 220).clamp(0, 1));
    setState(() {
      _at = i;
      _exhibit = _note = null;
      _retried = false;
      _missedLines.clear();
      _typing = wait > Duration.zero;
    });
    if (_typing) {
      _timer = Timer(wait, () {
        if (mounted) setState(() => _typing = false);
      });
    }
  }

  void _answer(JuryController s, Exhibit e, String line) {
    final c = _current;
    if (c.answeredBy(e.id, line)) return _settle(s, _Outcome.answered);
    // The right exhibit earns one more look for the line itself.
    if (!c.concede && e.id == c.answer && !_retried) {
      _buzz(s);
      setState(() {
        _retried = true;
        _missedLines.add(line);
        _note = 'Right exhibit, wrong line. One more try.';
      });
      return;
    }
    _credit--;
    _settle(s, c.concede ? _Outcome.overreached : _Outcome.missed);
  }

  void _concede(JuryController s) =>
      _settle(s, _current.concede ? _Outcome.conceded : _Outcome.yielded);

  void _settle(JuryController s, _Outcome o) {
    _buzz(s, strong: o.won);
    setState(() => _outcomes.add(o));
  }

  void _next(JuryController s) {
    if (_at < _challenges.length - 1 && _credit > 0) return _hear(s, _at + 1);
    setState(() {
      while (_outcomes.length < _challenges.length) {
        _outcomes.add(_Outcome.unheard);
      }
      _stage = _Stage.verdict;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = JuryScope.of(context);
    if (!widget.revisit && s.soloRecordFor(widget.file.id) != null) {
      return SoloResultScreen(args: _args);
    }
    return switch (_stage) {
      _Stage.brief => _brief(s),
      _Stage.objections => _objection(s),
      _Stage.verdict => _verdict(s),
    };
  }

  Widget _brief(JuryController s) {
    final c = widget.file;
    final daily = c.dailyReleaseDate != null;
    final against = _call == null ? null : other(_call!);
    final earlier = widget.revisit ? s.soloRecordFor(c.id)?.vote : null;
    return JuryPage(
      key: const ValueKey('brief'),
      title: widget.revisit
          ? 'Second look'
          : (daily ? 'This week’s case' : 'The Holdout'),
      eyebrow: widget.revisit
          ? 'New evidence'
          : (daily ? 'Weekly case' : 'Solo game'),
      bottom: PrimaryButton(
        'Face the room',
        key: const Key('holdout-start'),
        icon: Icons.groups_2_outlined,
        onPressed: _call == null ? null : () => _begin(s),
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
          if (earlier != null) ...[
            const SizedBox(height: 18),
            Panel(
              color: JColors.secondary,
              padding: 16,
              child: Text(
                'You said ${c.label(earlier)} before the last exhibit arrived. '
                'Read it, face the room again, then keep your verdict or '
                'change it. Either way earns +10.',
                style: const TextStyle(fontSize: 13, height: 1.6),
              ),
            ),
          ],
          const SizedBox(height: 18),
          const _HowItWorks(),
          const SizedBox(height: 30),
          SectionHeading('The evidence'),
          const SizedBox(height: 6),
          Text(
            'Read closely: the jurors will test you on the exact words. '
            '${_opened.length} of ${c.evidence.length} opened.',
            style: const TextStyle(color: JColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 14),
          for (final e in c.evidence)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ExhibitTile(
                exhibit: e,
                fresh: widget.revisit && c.arrivesOn(e) != null,
                opened: _opened.contains(e.id),
                onOpen: () => setState(() => _opened.add(e.id)),
              ),
            ),
          const SizedBox(height: 22),
          SectionHeading('Your first call'),
          const SizedBox(height: 6),
          const Text(
            'You can change it at the end, once you have heard the room.',
            style: TextStyle(color: JColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 14),
          _VerdictRow(
            file: c,
            selected: _call,
            onSelect: (d) => setState(() => _call = d),
          ),
          if (against != null) ...[
            const SizedBox(height: 14),
            Text(
              'Five jurors will argue ${c.label(against)}.',
              style: const TextStyle(color: JColors.muted, fontSize: 13),
            ),
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _objection(JuryController s) {
    final c = _current;
    final persona = personaById(c.by);
    final last = _at == _challenges.length - 1 || _credit <= 0;
    return JuryPage(
      // A fresh page per objection, and again once it is settled, so each
      // starts at the top.
      key: ValueKey('objection-$_at-$_decided'),
      title: 'The Holdout',
      eyebrow: 'Objection ${_at + 1} of ${_challenges.length}',
      bottom: !_decided
          ? null
          : PrimaryButton(
              last ? 'See how you did' : 'Next objection',
              key: const Key('holdout-next'),
              onPressed: () => _next(s),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 16),
          _RoomStrip(
            challenges: _challenges,
            outcomes: _outcomes,
            at: _at,
            credit: _credit,
          ),
          const SizedBox(height: 18),
          Text(
            'You said ${widget.file.label(_call!)}.',
            style: const TextStyle(color: JColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 14),
          _Speaker(id: c.by, persona: persona, active: !_decided),
          const SizedBox(height: 10),
          _Bubble(
            child: _typing
                ? Semantics(
                    liveRegion: true,
                    label: '${persona?.first ?? 'A juror'} is typing',
                    child: const Align(
                      alignment: Alignment.centerLeft,
                      child: TypingDots(),
                    ),
                  )
                : Arrive(
                    child: Text(
                      c.claim,
                      style: const TextStyle(fontSize: 16, height: 1.6),
                    ),
                  ),
          ),
          if (!_typing && !_decided) ...[
            const SizedBox(height: 24),
            Arrive(child: _respond(s)),
          ],
          if (_decided) ...[
            const SizedBox(height: 18),
            Arrive(
              child: _Settled(
                challenge: c,
                outcome: _outcomes[_at],
                file: widget.file,
                spent: _credit <= 0 && _at < _challenges.length - 1,
              ),
            ),
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _respond(JuryController s) {
    final picked = widget.file.evidence
        .where((e) => e.id == _exhibit)
        .firstOrNull;
    final concede = OutlinedButton.icon(
      key: const Key('holdout-concede'),
      onPressed: () => _concede(s),
      icon: const Icon(Icons.handshake_outlined, size: 20),
      label: const Text('That’s fair. I concede it.'),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(JSpace.touch),
        foregroundColor: JColors.ink,
        side: const BorderSide(color: JColors.border, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
    if (picked == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Eyebrow('Answer with the evidence'),
          const SizedBox(height: 6),
          const Text(
            'Pick the exhibit that settles it, then the exact line.',
            style: TextStyle(color: JColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 14),
          for (final e in widget.file.evidence)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _ExhibitPick(
                key: Key('pick-${e.id}'),
                exhibit: e,
                onTap: () => setState(() {
                  _exhibit = e.id;
                  _opened.add(e.id);
                }),
              ),
            ),
          const SizedBox(height: 10),
          concede,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            DepthIcon(
              evidenceIcon(picked.kind),
              tone: evidenceTone(picked.kind),
              size: 36,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    picked.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    picked.source,
                    style: JType.caption.copyWith(
                      color: JColors.muted,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
            if (!_retried)
              TextButton(
                onPressed: () => setState(() => _exhibit = null),
                child: const Text('Other exhibits'),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          _note ?? 'Tap the line that answers the objection.',
          style: TextStyle(
            fontSize: 13,
            color: _note == null ? JColors.muted : JColors.error,
            fontWeight: _note == null ? FontWeight.w400 : FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        Panel(
          padding: 8,
          child: Column(
            children: [
              for (final (i, line) in sentencesOf(picked.content).indexed)
                _LineChoice(
                  key: Key('line-$i'),
                  text: line,
                  missed: _missedLines.contains(line),
                  onTap: () => _answer(s, picked, line),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        concede,
      ],
    );
  }

  Widget _verdict(JuryController s) {
    final c = widget.file;
    final score = _score;
    final ready = _final != null && _reason.text.trim().length >= 20;
    return JuryPage(
      key: const ValueKey('verdict'),
      title: 'Your verdict',
      eyebrow: 'The Holdout',
      bottom: PrimaryButton(
        widget.revisit ? 'Seal my second look' : 'Seal my verdict',
        icon: Icons.lock_outline,
        loading: s.busy,
        onPressed: !ready
            ? null
            : () async {
                final result = widget.revisit
                    ? await s.revisitVerdict(
                        c.id,
                        _final!,
                        reason: _reason.text.trim(),
                        reviewed: _opened.length,
                        game: score,
                      )
                    : await s.giveSoloVerdict(
                        c.id,
                        _final!,
                        reason: _reason.text.trim(),
                        reviewed: _opened.length,
                        guess: _guess,
                        game: score,
                      );
                if (result != null && mounted) {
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
          HoldoutCard(
            score: score,
            jurors: [for (final ch in _challenges) ch.by],
            won: [for (final o in _outcomes) o.won],
          ),
          const SizedBox(height: 12),
          _Review(file: c, challenges: _challenges, outcomes: _outcomes),
          const SizedBox(height: 26),
          SectionHeading('Your final verdict'),
          const SizedBox(height: 6),
          Text(
            _final == _call
                ? 'You opened with ${c.label(_call!)}. Keep it, or change it '
                      'now that you have heard the room.'
                : 'You opened with ${c.label(_call!)}. Changing your mind '
                      'after hearing the room is allowed.',
            style: const TextStyle(color: JColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 14),
          _VerdictRow(
            file: c,
            selected: _final,
            onSelect: (d) => setState(() => _final = d),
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
          if (!widget.revisit) ...[
            const SizedBox(height: 18),
            RoomGuess(
              value: _guess,
              verdict: _final == null ? null : c.label(_final!),
              onChanged: (v) => setState(() => _guess = v),
            ),
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _VerdictRow extends StatelessWidget {
  const _VerdictRow({
    required this.file,
    required this.selected,
    required this.onSelect,
  });
  final CaseFile file;
  final Decision? selected;
  final ValueChanged<Decision> onSelect;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final d in Decision.values) ...[
        Expanded(
          child: VerdictChoice(
            label: file.label(d),
            icon: d == Decision.responsible
                ? Icons.gavel_rounded
                : Icons.do_not_disturb_on_outlined,
            selected: selected == d,
            onTap: () => onSelect(d),
          ),
        ),
        if (d == Decision.responsible) const SizedBox(width: 12),
      ],
    ],
  );
}

/// The rules, with the five jurors who will argue against the player.
class _HowItWorks extends StatelessWidget {
  const _HowItWorks();
  @override
  Widget build(BuildContext context) => Panel(
    color: JColors.ink,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Eyebrow('How the Holdout works', dark: true),
        const SizedBox(height: 8),
        Text(
          'Five jurors will see it the other way.',
          style: JType.display(22, JColors.surface),
        ),
        const SizedBox(height: 10),
        const Text(
          'Make your call. Each juror then raises one objection to it. Answer '
          'with the exact line of evidence that settles it, or concede the '
          'point if it is fair. Three weak answers and the room stops '
          'listening.',
          style: TextStyle(color: JColors.onDarkMuted, height: 1.6),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 14,
          runSpacing: 10,
          children: [
            for (final p in personas)
              SizedBox(
                width: 56,
                child: Column(
                  children: [
                    JurorEmblem(id: p.id, name: p.name, size: 40),
                    const SizedBox(height: 6),
                    Text(
                      p.first,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: JColors.surface,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

/// The five jurors in the order they object, how each went, and the
/// credibility left.
class _RoomStrip extends StatelessWidget {
  const _RoomStrip({
    required this.challenges,
    required this.outcomes,
    required this.at,
    required this.credit,
  });
  final List<Challenge> challenges;
  final List<_Outcome> outcomes;
  final int at, credit;
  @override
  Widget build(BuildContext context) => Panel(
    padding: 14,
    child: Row(
      children: [
        Expanded(
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (i, c) in challenges.indexed)
                _seat(i, c, i < outcomes.length ? outcomes[i] : null),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Semantics(
          label: 'Credibility: $credit of $_credibility',
          excludeSemantics: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < _credibility; i++)
                    Icon(
                      i < credit ? Icons.shield_rounded : Icons.shield_outlined,
                      size: 18,
                      color: i < credit
                          ? JColors.brand
                          : JColors.muted.withValues(alpha: .35),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Credibility',
                style: JType.caption.copyWith(
                  color: JColors.muted,
                  fontSize: 9,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _seat(int i, Challenge c, _Outcome? o) {
    final name = personaById(c.by)?.name ?? 'A juror';
    final status = o == null
        ? (i == at ? 'objecting now' : 'waiting')
        : (o.won ? 'won over' : 'not moved');
    return Semantics(
      label: '$name, $status',
      excludeSemantics: true,
      child: Opacity(
        opacity: o == null ? (i == at ? 1 : .45) : (o.won ? 1 : .5),
        child: JurorEmblem(
          id: c.by,
          name: name,
          size: 34,
          active: i == at && o == null,
          ring: o?.won == true ? JColors.success : null,
        ),
      ),
    );
  }
}

class _Speaker extends StatelessWidget {
  const _Speaker({
    required this.id,
    required this.persona,
    required this.active,
  });
  final String id;
  final Persona? persona;
  final bool active;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      JurorEmblem(
        id: id,
        name: persona?.name ?? 'A juror',
        size: 44,
        active: active,
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              persona?.name ?? 'A juror',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            Text(
              persona?.role ?? 'Juror',
              style: const TextStyle(color: JColors.muted, fontSize: 12),
            ),
          ],
        ),
      ),
    ],
  );
}

/// A juror's words: a speech bubble whose corner points back at them.
class _Bubble extends StatelessWidget {
  const _Bubble({required this.child, this.tone});
  final Widget child;

  /// A tint for replies: success green when won over.
  final Color? tone;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
    decoration: BoxDecoration(
      color: tone == null
          ? JColors.surface
          : Color.lerp(JColors.surface, tone, .08),
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(6),
        topRight: Radius.circular(20),
        bottomLeft: Radius.circular(20),
        bottomRight: Radius.circular(20),
      ),
      border: Border.all(color: tone?.withValues(alpha: .35) ?? JColors.border),
      boxShadow: JDepth.card,
    ),
    child: child,
  );
}

class _ExhibitPick extends StatelessWidget {
  const _ExhibitPick({super.key, required this.exhibit, required this.onTap});
  final Exhibit exhibit;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: JColors.surface,
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: JColors.border),
        ),
        child: Row(
          children: [
            DepthIcon(
              evidenceIcon(exhibit.kind),
              tone: evidenceTone(exhibit.kind),
              size: 36,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    exhibit.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    exhibit.summary,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: JColors.muted),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: JColors.muted),
          ],
        ),
      ),
    ),
  );
}

/// One sentence of an exhibit, played as an answer by tapping it.
class _LineChoice extends StatelessWidget {
  const _LineChoice({
    super.key,
    required this.text,
    required this.missed,
    required this.onTap,
  });
  final String text;
  final bool missed;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: !missed,
    enabled: !missed,
    child: InkWell(
      onTap: missed ? null : onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: JSpace.touch),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Icon(
                missed ? Icons.close_rounded : Icons.format_quote_rounded,
                size: 16,
                color: missed ? JColors.error : JColors.glow,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  height: 1.55,
                  color: missed ? JColors.muted : JColors.ink,
                  decoration: missed ? TextDecoration.lineThrough : null,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// What the juror says once an objection is settled, and why.
class _Settled extends StatelessWidget {
  const _Settled({
    required this.challenge,
    required this.outcome,
    required this.file,
    required this.spent,
  });
  final Challenge challenge;
  final _Outcome outcome;
  final CaseFile file;

  /// Credibility ran out on this answer, with objections still to come.
  final bool spent;

  @override
  Widget build(BuildContext context) {
    final c = challenge;
    final persona = personaById(c.by);
    final reply = switch (outcome) {
      _Outcome.answered || _Outcome.conceded => c.won,
      _Outcome.overreached =>
        'You’re reaching. That was a fair point, and nothing in the file '
            'answers it.',
      _Outcome.yielded =>
        'Then you’ve given me that one, and I’m keeping my vote.',
      _ => _unmoved[c.by] ?? 'That doesn’t answer my point.',
    };
    final (heading, tone) = switch (outcome) {
      _Outcome.answered => ('Why it works', JColors.success),
      _Outcome.conceded => ('Why conceding was right', JColors.success),
      _Outcome.overreached => ('This one was fair', JColors.error),
      _Outcome.yielded => ('You could have answered this', JColors.brand),
      _ => ('The line that settles it', JColors.error),
    };
    final answer = c.concede
        ? null
        : file.evidence.where((e) => e.id == c.answer).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            JurorEmblem(
              id: c.by,
              name: persona?.name ?? 'A juror',
              size: 32,
              ring: outcome.won ? JColors.success : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Bubble(
                tone: outcome.won ? JColors.success : null,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      outcome.won
                          ? '${persona?.first ?? 'The juror'} is won over'
                          : '${persona?.first ?? 'The juror'} is not moved',
                      style: JType.caption.copyWith(
                        color: outcome.won ? JColors.success : JColors.muted,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(reply, style: const TextStyle(height: 1.55)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Panel(
          color: JColors.secondary,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: tone,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Eyebrow(heading)),
                  if (outcome == _Outcome.missed ||
                      outcome == _Outcome.overreached)
                    Text(
                      '−1 credibility',
                      style: JType.caption.copyWith(color: JColors.error),
                    ),
                ],
              ),
              if (answer != null) ...[
                const SizedBox(height: 12),
                QuotedLine(exhibit: answer, quote: c.quote!),
              ],
              if (c.concede && !outcome.won) ...[
                const SizedBox(height: 8),
                const Text(
                  'No exhibit answers it. The honest move was to concede.',
                  style: TextStyle(fontWeight: FontWeight.w700, height: 1.5),
                ),
              ],
              const SizedBox(height: 10),
              Text(c.why, style: const TextStyle(height: 1.6)),
            ],
          ),
        ),
        if (spent) ...[
          const SizedBox(height: 14),
          Panel(
            color: JColors.ink,
            child: Row(
              children: [
                const Icon(Icons.shield_outlined, color: JColors.accent),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Your credibility is spent. The rest of the room has '
                    'stopped listening.',
                    style: TextStyle(
                      color: JColors.surface.withValues(alpha: .92),
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// The sentence of an exhibit that holds a quote, with the quote marked.
class QuotedLine extends StatelessWidget {
  const QuotedLine({super.key, required this.exhibit, required this.quote});
  final Exhibit exhibit;
  final String quote;
  @override
  Widget build(BuildContext context) {
    final line = sentencesOf(
      exhibit.content,
    ).firstWhere((l) => l.contains(quote), orElse: () => quote);
    final at = line.indexOf(quote);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: JColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: JColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            exhibit.title.toUpperCase(),
            style: JType.caption.copyWith(color: JColors.muted, fontSize: 10),
          ),
          const SizedBox(height: 6),
          Text.rich(
            TextSpan(
              style: const TextStyle(height: 1.6, color: JColors.ink),
              children: [
                TextSpan(text: line.substring(0, at < 0 ? 0 : at)),
                TextSpan(
                  text: at < 0 ? line : quote,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    backgroundColor: JColors.accent.withValues(alpha: .55),
                  ),
                ),
                if (at >= 0) TextSpan(text: line.substring(at + quote.length)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Every objection again, with how it went and why, to learn from.
class _Review extends StatelessWidget {
  const _Review({
    required this.file,
    required this.challenges,
    required this.outcomes,
  });
  final CaseFile file;
  final List<Challenge> challenges;
  final List<_Outcome> outcomes;
  @override
  Widget build(BuildContext context) => Panel(
    padding: 0,
    child: Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        title: const Text(
          'Review the objections',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        children: [
          for (final (i, c) in challenges.indexed) ...[
            if (i > 0) const Divider(height: 24),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                JurorEmblem(
                  id: c.by,
                  name: personaById(c.by)?.name ?? 'A juror',
                  size: 30,
                  ring: outcomes[i].won ? JColors.success : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${personaById(c.by)?.first ?? 'Juror'} · '
                        '${_label(outcomes[i])}',
                        style: JType.caption.copyWith(
                          color: outcomes[i].won
                              ? JColors.success
                              : JColors.muted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(c.claim, style: const TextStyle(height: 1.5)),
                      const SizedBox(height: 6),
                      Text(
                        c.why,
                        style: const TextStyle(
                          color: JColors.muted,
                          fontSize: 12,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    ),
  );

  static String _label(_Outcome o) => switch (o) {
    _Outcome.answered => 'answered',
    _Outcome.conceded => 'conceded fairly',
    _Outcome.missed => 'missed',
    _Outcome.yielded => 'given away',
    _Outcome.overreached => 'a fair point, argued',
    _Outcome.unheard => 'never heard',
  };
}

/// How a Holdout went: stars, a headline and the five jurors. [won] runs in
/// the order of [jurors]; leave it empty when only the totals are known.
class HoldoutCard extends StatelessWidget {
  const HoldoutCard({
    super.key,
    required this.score,
    this.jurors = const [],
    this.won = const [],
  });
  final HoldoutScore score;
  final List<String> jurors;
  final List<bool> won;

  static String headline(HoldoutScore s) => switch (s.stars) {
    3 => 'You turned the whole room.',
    2 => 'You turned most of the room.',
    1 => s.persuaded == 1 ? 'You turned a juror.' : 'You turned a few jurors.',
    _ => 'The room held against you.',
  };

  @override
  Widget build(BuildContext context) {
    final animate = !MediaQuery.disableAnimationsOf(context);
    return Panel(
      color: JColors.ink,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Eyebrow('The Holdout', dark: true),
          const SizedBox(height: 10),
          Semantics(
            label: '${score.stars} of 3 stars',
            excludeSemantics: true,
            child: Row(
              children: [
                for (var i = 0; i < 3; i++)
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: animate ? 0 : 1, end: 1),
                    duration: Duration(milliseconds: 420 + i * 160),
                    curve: Curves.easeOutBack,
                    builder: (context, t, child) =>
                        Transform.scale(scale: t, child: child),
                    child: Icon(
                      i < score.stars
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      size: 34,
                      color: i < score.stars
                          ? JColors.accent
                          : JColors.onDarkMuted.withValues(alpha: .4),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(headline(score), style: JType.display(26, JColors.surface)),
          const SizedBox(height: 6),
          Text(
            'You won over ${score.persuaded} of ${score.jurors} jurors. '
            '${score.right} of ${score.tried} '
            '${score.tried == 1 ? 'answer' : 'answers'} held up'
            '${score.fair ? ', and you conceded the fair point.' : '.'}',
            style: const TextStyle(color: JColors.onDarkMuted, height: 1.55),
          ),
          if (jurors.isNotEmpty) ...[
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final (i, id) in jurors.indexed)
                  Opacity(
                    opacity: i < won.length && won[i] ? 1 : .45,
                    child: JurorEmblem(
                      id: id,
                      name: personaById(id)?.name ?? 'A juror',
                      size: 34,
                      ring: i < won.length && won[i] ? JColors.success : null,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
