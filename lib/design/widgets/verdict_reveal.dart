import 'package:flutter/material.dart';
import '../../core/models/models.dart';
import '../tokens.dart';

/// The verdict words for a case category: a civil case asks about liability,
/// a criminal one about guilt.
String verdictLabel(String category, Decision d) => category == 'Civil'
    ? (d == Decision.responsible ? 'Liable' : 'Not liable')
    : (d == Decision.responsible ? 'Guilty' : 'Not guilty');

/// "How everyone voted": two bars that fill in turn while their percentages
/// count up, with this juror's own call marked. Aggregates only.
class VerdictReveal extends StatefulWidget {
  const VerdictReveal({
    super.key,
    required this.split,
    required this.category,
    this.yours,
    this.dark = false,
    this.title = 'How everyone voted',
  });
  final CaseSplit split;
  final String category, title;
  final Decision? yours;
  final bool dark;
  @override
  State<VerdictReveal> createState() => _VerdictRevealState();
}

class _VerdictRevealState extends State<VerdictReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
    } else if (!_c.isAnimating && _c.value == 0) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final split = widget.split;
    final ink = widget.dark ? JColors.surface : JColors.ink;
    final muted = widget.dark ? JColors.onDarkMuted : JColors.muted;
    final minority =
        widget.yours != null &&
        split.total > 1 &&
        split.isMinority(widget.yours!);
    return Semantics(
      label:
          '${widget.title}: ${split.percentFor(Decision.responsible)} percent ${verdictLabel(widget.category, Decision.responsible)}, '
          '${split.percentFor(Decision.notResponsible)} percent ${verdictLabel(widget.category, Decision.notResponsible)}, '
          'from ${split.total} jurors.',
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            double phase(double begin, double end) => Curves.easeOutCubic
                .transform(((_c.value - begin) / (end - begin)).clamp(0, 1));
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.title.toUpperCase(),
                        style: JType.caption.copyWith(color: muted),
                      ),
                    ),
                    Text(
                      '${(split.total * phase(0, .6)).round()} jurors',
                      style: TextStyle(color: muted, fontSize: 12),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                for (final (i, d) in Decision.values.indexed) ...[
                  _bar(d, phase(.1 + i * .2, .7 + i * .2), ink, muted),
                  const SizedBox(height: 12),
                ],
                AnimatedOpacity(
                  opacity: minority && _c.value > .85 ? 1 : 0,
                  duration: const Duration(milliseconds: 300),
                  child: minority
                      ? Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: JColors.accent.withValues(alpha: .22),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.campaign_outlined,
                                size: 16,
                                color: ink,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  'Lone voice: most jurors saw it the other way.',
                                  style: TextStyle(
                                    color: ink,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _bar(Decision d, double t, Color ink, Color muted) {
    final share = widget.split.total == 0
        ? 0.0
        : widget.split.countFor(d) / widget.split.total;
    final mine = widget.yours == d;
    final fill = mine ? JColors.accent : JColors.glow.withValues(alpha: .55);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            // Wraps at large text sizes rather than pushing the figure off.
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    verdictLabel(widget.category, d),
                    style: TextStyle(
                      color: ink,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  if (mine) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: JColors.accent,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'YOUR VERDICT',
                        style: TextStyle(
                          color: JColors.ink,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: .8,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${(share * 100 * t).round()}%',
              style: JType.display(22, ink),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Stack(
            children: [
              Container(
                height: 12,
                color: (widget.dark ? JColors.surface : JColors.ink).withValues(
                  alpha: .08,
                ),
              ),
              FractionallySizedBox(
                widthFactor: (share * t).clamp(0, 1),
                child: Container(
                  height: 12,
                  decoration: BoxDecoration(
                    color: fill,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
