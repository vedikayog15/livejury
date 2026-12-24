import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/models/models.dart';
import '../../core/state/jury_controller.dart';
import '../../design/tokens.dart';
import '../../design/widgets/jury_widgets.dart';
import 'solo_screens.dart';

/// Where a friend's challenge link lands once signed in: who sent it and the
/// case, then the case itself. Their verdict stays sealed until yours is in.
class ChallengeScreen extends StatefulWidget {
  const ChallengeScreen({super.key});
  @override
  State<ChallengeScreen> createState() => _ChallengeScreenState();
}

class _ChallengeScreenState extends State<ChallengeScreen> {
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final s = JuryScope.of(context);
      // Load again now that the juror is signed in, so their own verdict and
      // the sender's (if both are in) come with it.
      final c = await s.loadChallenge();
      s.pendingChallenge = null;
      if (c != null && !c.isMine && c.myVote != null) {
        await s.answerChallengeFor(c.caseId);
      }
      if (mounted) setState(() => _loading = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = JuryScope.of(context);
    final c = s.challenge;
    if (_loading && c == null) {
      return const JuryPage(
        title: 'A challenge',
        child: Padding(
          padding: EdgeInsets.only(top: 80),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }
    if (c == null) {
      return JuryPage(
        title: 'A challenge',
        child: EmptyState(
          title: 'That challenge could not be found.',
          body:
              'The link may be mistyped or incomplete. Ask your friend to send it again.',
          action: PrimaryButton(
            'Back to the lobby',
            onPressed: () {
              s.dismissChallenge();
              home(context);
            },
          ),
        ),
      );
    }
    if (c.isMine) return _mine(context, s, c);
    final mine = c.myVote;
    return JuryPage(
      title: 'A challenge',
      eyebrow: c.isMini ? 'Daily mini' : 'Case',
      bottom: mine != null
          ? PrimaryButton(
              'See how everyone voted',
              onPressed: () => _open(context, s, c),
            )
          : c.open
          ? PrimaryButton(
              'Take the case',
              key: const Key('take-challenge'),
              icon: Icons.gavel_rounded,
              onPressed: () => _open(context, s, c),
            )
          : PrimaryButton(
              'Play today’s mini',
              onPressed: () {
                s.dismissChallenge();
                go(context, '/mini', replace: true);
              },
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 24),
          const DepthIcon(
            Icons.balance_rounded,
            tone: DepthTone.apricot,
            size: 60,
          ),
          const SizedBox(height: 20),
          Eyebrow('From ${c.from}'),
          const SizedBox(height: 8),
          Text(
            mine == null
                ? '${c.from} wants your verdict.'
                : 'You have both decided.',
            style: JType.display(34),
          ),
          const SizedBox(height: 14),
          Panel(
            color: JColors.secondary,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Eyebrow('The case'),
                const SizedBox(height: 6),
                Text(c.title, style: JType.display(22)),
              ],
            ),
          ),
          const SizedBox(height: 18),
          if (mine != null && c.theirVote != null)
            FaceOffCard(challenge: c, yours: mine)
          else if (!c.open)
            const Text(
              'That mini has closed for the day, so it can no longer be '
              'answered. Today’s is waiting, and takes a minute.',
              style: TextStyle(height: 1.65),
            )
          else
            Text(
              '${c.from} has sealed their verdict. Give yours and both are '
              'revealed side by side. ${c.from} will see your verdict too.',
              style: const TextStyle(height: 1.65),
            ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _mine(BuildContext context, JuryController s, FriendChallenge c) {
    final n = c.answers ?? 0;
    return JuryPage(
      title: 'Your challenge',
      bottom: PrimaryButton(
        'Send it to someone else',
        icon: Icons.ios_share_rounded,
        onPressed: () async {
          final text =
              'I’ve given my verdict on “${c.title}”. What’s yours? Mine '
              'stays sealed until you answer.\n${challengeLink(c.code)}';
          try {
            await Share.share(text, subject: 'A Live Jury challenge');
          } catch (_) {
            await Clipboard.setData(ClipboardData(text: text));
            if (context.mounted) toast(context, 'Link copied.');
          }
        },
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 24),
          Text(c.title, style: JType.display(32)),
          const SizedBox(height: 12),
          Text(
            n == 0
                ? 'This is your own challenge link. Nobody has answered yet.'
                : n == 1
                ? 'One friend has answered. You were told what they said.'
                : '$n friends have answered. You were told what each said.',
            style: const TextStyle(height: 1.65),
          ),
          const SizedBox(height: 20),
          TextButton(
            onPressed: () {
              s.dismissChallenge();
              home(context);
            },
            child: const Text('Back to the lobby'),
          ),
        ],
      ),
    );
  }

  void _open(BuildContext context, JuryController s, FriendChallenge c) {
    if (c.isMini) {
      go(context, '/mini', replace: true);
      return;
    }
    final file = s.cases.where((f) => f.id == c.caseId).firstOrNull;
    if (file == null) {
      toast(context, 'That case is not in your library yet. Try again soon.');
      return;
    }
    go(context, '/solo', arguments: file, replace: true);
  }
}
