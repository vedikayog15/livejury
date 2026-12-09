import 'package:flutter/material.dart';
import '../../core/models/play.dart';
import '../tokens.dart';
import 'depth.dart';

/// The mark a juror is known by in the room.
class EmblemStyle {
  const EmblemStyle(this.icon, this.tone);
  final IconData icon;
  final DepthTone tone;
}

const _personaEmblems = {
  'maya': EmblemStyle(Icons.search_rounded, DepthTone.violet),
  'theo': EmblemStyle(Icons.schedule_rounded, DepthTone.apricot),
  'imani': EmblemStyle(Icons.volunteer_activism_outlined, DepthTone.clay),
  'sam': EmblemStyle(Icons.swap_horiz_rounded, DepthTone.night),
  'noor': EmblemStyle(Icons.architecture_rounded, DepthTone.forest),
};

const _playerIcons = [
  Icons.balance_rounded,
  Icons.history_edu_rounded,
  Icons.lightbulb_outline_rounded,
  Icons.key_rounded,
  Icons.explore_outlined,
  Icons.visibility_outlined,
  Icons.menu_book_rounded,
  Icons.hourglass_empty_rounded,
  Icons.shield_outlined,
  Icons.anchor_rounded,
  Icons.local_florist_outlined,
  Icons.star_outline_rounded,
];
const _playerTones = [
  DepthTone.glow,
  DepthTone.violet,
  DepthTone.apricot,
  DepthTone.forest,
  DepthTone.clay,
  DepthTone.night,
];

/// A persona's emblem, or one chosen from a real player's id so the same
/// person always carries the same mark.
EmblemStyle emblemFor(String id) {
  final persona = personaForJuror(id) ?? personaById(id);
  if (persona != null) return _personaEmblems[persona.id]!;
  final h = id.codeUnits.fold<int>(17, (a, b) => (a * 31 + b) & 0x7fffffff);
  return EmblemStyle(
    _playerIcons[h % _playerIcons.length],
    _playerTones[(h ~/ _playerIcons.length) % _playerTones.length],
  );
}

/// A juror's emblem: a small lit disc with their mark. [active] rings it in
/// apricot while they speak or type; [ring] marks a state, such as a juror
/// won over in The Holdout.
class JurorEmblem extends StatelessWidget {
  const JurorEmblem({
    super.key,
    required this.id,
    required this.name,
    this.size = 36,
    this.active = false,
    this.ring,
  });
  final String id, name;
  final double size;
  final bool active;
  final Color? ring;

  @override
  Widget build(BuildContext context) {
    final style = emblemFor(id);
    final tone = style.tone;
    final outline = ring ?? (active ? JColors.accent : null);
    return Semantics(
      label: name,
      image: true,
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 260),
        width: size,
        height: size,
        padding: EdgeInsets.all(outline == null ? 0 : 2.2),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: outline ?? Colors.transparent,
          boxShadow: [
            if (outline != null)
              BoxShadow(
                color: outline.withValues(alpha: .45),
                blurRadius: size * .35,
              ),
          ],
        ),
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: const Alignment(-.6, -1),
              end: const Alignment(.6, 1),
              colors: [tone.light, tone.dark],
            ),
            border: Border.all(
              color: JColors.surface.withValues(alpha: .75),
              width: outline == null ? 1 : 1.4,
            ),
            boxShadow: [
              BoxShadow(
                color: tone.cast,
                blurRadius: size * .28,
                spreadRadius: -size * .08,
                offset: Offset(0, size * .14),
              ),
            ],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // A soft highlight, as if lit from above.
              Positioned(
                top: size * .08,
                left: size * .2,
                right: size * .2,
                height: size * .3,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(size),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.white.withValues(alpha: .38),
                        Colors.white.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
              Icon(style.icon, size: size * .46, color: tone.ink),
            ],
          ),
        ),
      ),
    );
  }
}
