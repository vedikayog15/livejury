import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/models/models.dart';
import '../tokens.dart';
import 'jury_widgets.dart';
import 'verdict_reveal.dart';

/// What a verdict card says: the case, the call, and how many agreed. No
/// reasoning and no spoilers beyond the split, so it can be posted anywhere.
class VerdictCardData {
  const VerdictCardData({
    required this.title,
    required this.category,
    required this.vote,
    required this.split,
    required this.kind,
    this.streak = 0,
    this.swayed = 0,
  });
  final String title, category;

  /// A short label for the kind of play, such as “Weekly case”.
  final String kind;
  final Decision vote;
  final CaseSplit split;
  final int streak, swayed;
}

/// The card as an image: 360 × 450, shared at three times that.
class VerdictCard extends StatelessWidget {
  const VerdictCard({super.key, required this.data});
  final VerdictCardData data;
  static const size = Size(360, 450);

  @override
  Widget build(BuildContext context) {
    final d = data;
    final pct = d.split.percentFor(d.vote);
    final minority = d.split.total > 1 && d.split.isMinority(d.vote);
    return SizedBox.fromSize(
      size: size,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF232955), JColors.ink],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              right: -40,
              bottom: 40,
              child: Icon(
                Icons.balance_rounded,
                size: 220,
                color: JColors.surface.withValues(alpha: .05),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 28, 28, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.gavel_rounded,
                        size: 14,
                        color: JColors.accent,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'LIVE JURY · ${d.kind.toUpperCase()}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: JType.caption.copyWith(
                            color: JColors.accent,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    d.title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: JType.display(28, JColors.surface),
                  ),
                  const Spacer(),
                  Text(
                    'MY VERDICT',
                    style: JType.caption.copyWith(
                      color: JColors.onDarkMuted,
                      fontSize: 10,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    verdictLabel(d.category, d.vote),
                    style: JType.display(46, JColors.accent),
                  ),
                  const SizedBox(height: 18),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: SizedBox(
                      height: 12,
                      child: Stack(
                        children: [
                          const Positioned.fill(
                            child: ColoredBox(color: JColors.raised),
                          ),
                          FractionallySizedBox(
                            widthFactor: (pct / 100).clamp(0.02, 1.0),
                            child: const ColoredBox(color: JColors.glow),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '$pct% of ${d.split.total} jurors agreed',
                    style: const TextStyle(
                      color: JColors.surface,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (minority)
                        const _Chip(Icons.campaign_outlined, 'The lone voice'),
                      if (d.swayed > 0)
                        _Chip(
                          Icons.forum_outlined,
                          d.swayed == 1
                              ? 'Swayed a juror'
                              : 'Swayed ${d.swayed} jurors',
                        ),
                      if (d.streak > 1)
                        _Chip(
                          Icons.local_fire_department_outlined,
                          '${d.streak}-day streak',
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Container(height: 1, color: JColors.raised),
                  const SizedBox(height: 12),
                  const Text(
                    'What’s your verdict?  live-jury.web.app',
                    style: TextStyle(color: JColors.onDarkMuted, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.icon, this.label);
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: JColors.raised,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: JColors.accent),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            color: JColors.surface,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

/// Shows the card and shares it as an image, or as text where images cannot
/// be shared. Copies the text when sharing is unavailable altogether.
Future<void> shareVerdict(
  BuildContext context, {
  required VerdictCardData data,
  required String text,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _ShareSheet(data: data, text: text),
);

class _ShareSheet extends StatefulWidget {
  const _ShareSheet({required this.data, required this.text});
  final VerdictCardData data;
  final String text;
  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<_ShareSheet> {
  final _card = GlobalKey();
  bool _busy = false;

  Future<void> _shareImage() async {
    setState(() => _busy = true);
    try {
      final boundary =
          _card.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (png == null) throw StateError('No image');
      await Share.shareXFiles(
        [
          XFile.fromData(
            png.buffer.asUint8List(),
            mimeType: 'image/png',
            name: 'live-jury-verdict.png',
          ),
        ],
        text: widget.text,
        subject: 'My Live Jury verdict',
      );
    } catch (_) {
      await _shareText();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _shareText() async {
    try {
      await Share.share(widget.text, subject: 'My Live Jury verdict');
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: widget.text));
      if (mounted) toast(context, 'Copied. Paste it anywhere.');
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Share your verdict', style: JType.display(24)),
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: FittedBox(
                  child: RepaintBoundary(
                    key: _card,
                    child: VerdictCard(data: widget.data),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              PrimaryButton(
                'Share image',
                key: const Key('share-image'),
                icon: Icons.ios_share_rounded,
                loading: _busy,
                onPressed: _busy ? null : _shareImage,
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: _busy ? null : _shareText,
                child: const Text('Share as text instead'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
