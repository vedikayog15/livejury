import 'dart:math';
import '../data/case_plays.dart';
import '../models/models.dart';
import '../models/play.dart';

/// Something a simulated juror is about to say.
class Beat {
  const Beat({
    required this.id,
    required this.jurorId,
    required this.text,
    this.cites,
    this.replyTo,
    this.note,
    this.reaction,
  });
  final String id, jurorId, text;
  final String? cites, replyTo, note;

  /// A reaction the juror also leaves on the message they reply to.
  final Reaction? reaction;

  /// How long the juror appears to type before the message lands.
  Duration get typing =>
      Duration(milliseconds: (700 + text.length * 20).clamp(1100, 3600));
}

/// The discussion in a demo room. Simulated jurors open with their positions,
/// answer what the player actually says (the exhibit they cite, the words
/// they use, the side they took), argue with each other, and can be won over
/// by evidence. Nothing is repeated.
///
/// All state lives in [JuryRound.sim], so a round resumed later carries on
/// where it stopped and the final tally reflects who was persuaded.
class RoomTalk {
  RoomTalk(this.file, this.round, {this.playerName = 'you', Random? random})
    : script = scriptFor(file),
      _random = random ?? Random() {
    _init();
  }
  final CaseFile file;
  final JuryRound round;
  final RoomScript script;
  final String playerName;
  final Random _random;

  /// How much evidence it takes to move each persona.
  static const _firmness = {
    'imani': 1.5,
    'sam': 1.5,
    'theo': 2.0,
    'noor': 2.5,
    'maya': 2.5,
  };

  Map<String, dynamic> get _s => round.sim;
  List<Juror> get _sims => round.jurors.where((j) => j.isDemo).toList();
  Map<String, dynamic> get _leans => _s['leans'] as Map<String, dynamic>;
  Map<String, dynamic> get _sway => _s['sway'] as Map<String, dynamic>;
  List<dynamic> get _used => _s['used'] as List<dynamic>;
  List<dynamic> get _cited => _s['cited'] as List<dynamic>;

  void _init() {
    if (_s['leans'] is Map) return;
    var alternate = false;
    _s
      ..['leans'] = {
        for (final j in _sims)
          j.id:
              (script.leans[personaForJuror(j.id)?.id] ??
                      ((alternate = !alternate)
                          ? Decision.notResponsible
                          : Decision.responsible))
                  .name,
      }
      ..['sway'] = <String, dynamic>{}
      ..['used'] = <dynamic>[]
      ..['cited'] = <dynamic>[]
      ..['nudges'] = 0
      ..['n'] = 0;
  }

  /// Where a simulated juror stands right now.
  Decision leanOf(String jurorId) =>
      _leans[jurorId] == Decision.responsible.name
      ? Decision.responsible
      : Decision.notResponsible;

  /// How the simulated jurors would vote if voting opened now.
  Map<String, Decision> votes() => {for (final j in _sims) j.id: leanOf(j.id)};

  /// Simulated jurors the player's own messages turned, in order.
  Set<String> get won => {
    for (final id in _s['won'] as List? ?? const []) '$id',
  };

  String _id() {
    _s['n'] = (_s['n'] as int? ?? 0) + 1;
    return 'sim-msg-${_s['n']}';
  }

  String? get _last => _s['last'] as String?;
  String? _seatOf(String? personaId) {
    for (final j in _sims) {
      if (personaForJuror(j.id)?.id == personaId) return j.id;
    }
    return null;
  }

  /// A juror on [side] to speak, preferring one who did not speak last.
  String? _speaker(Decision side, {String? except}) {
    final pool = [
      for (final j in _sims)
        if (leanOf(j.id) == side && j.id != except) j.id,
    ];
    if (pool.isEmpty) return null;
    final fresh = pool.where((id) => id != _last).toList();
    final pick = (fresh.isEmpty
        ? pool
        : fresh)[_random.nextInt((fresh.isEmpty ? pool : fresh).length)];
    return pick;
  }

  Beat _say(
    String jurorId,
    String text, {
    String? cites,
    String? replyTo,
    String? note,
    Reaction? reaction,
    String? line,
    String? id,
  }) {
    if (line != null) _used.add(line);
    _s['last'] = jurorId;
    return Beat(
      id: id ?? _id(),
      jurorId: jurorId,
      text: text,
      cites: cites,
      replyTo: replyTo,
      note: note,
      reaction: reaction,
    );
  }

  /// The opening exchange once discussion begins.
  List<Beat> opening() {
    final beats = <Beat>[];
    final posted = <int, String>{};
    for (final (i, o) in script.openers.indexed) {
      final seat = _seatOf(o.by);
      if (seat == null || _used.contains('o$i')) continue;
      final id = 'sim-open-$i';
      posted[i] = id;
      beats.add(
        _say(
          seat,
          o.text,
          cites: o.cites,
          replyTo: o.reply == null ? null : posted[o.reply],
          line: 'o$i',
          id: id,
        ),
      );
    }
    // The last opener invites the player in. If that juror is not seated,
    // someone else does it.
    final inviter = script.openers.isEmpty ? null : script.openers.last.by;
    if (_seatOf(inviter) == null && _sims.isNotEmpty) {
      final seat =
          _speaker(Decision.responsible) ?? _speaker(Decision.notResponsible)!;
      beats.add(
        _say(
          seat,
          'Over to you, $playerName. Where did your first vote land, and which exhibit carried it?',
        ),
      );
    }
    return beats;
  }

  bool _mentions(String text, String key) => RegExp(
    '(^|[^a-z0-9])${RegExp.escape(key.toLowerCase())}(\$|[^a-z0-9])',
  ).hasMatch(text);

  /// The best unused point for [side], matched to what was just said.
  ScriptLine? _point(Decision side, String said, String? cites) {
    final lines = script.points[side] ?? const [];
    final prefix = side == Decision.responsible ? 'r' : 'n';
    ScriptLine? best;
    String? bestKey;
    var bestScore = double.negativeInfinity;
    for (final (i, line) in lines.indexed) {
      final key = '$prefix$i';
      if (_used.contains(key)) continue;
      var score = _random.nextDouble();
      if (cites != null && line.cites == cites) score += 3;
      var hits = 0;
      for (final k in line.keys) {
        if (_mentions(said, k)) hits++;
      }
      score += min(hits, 2) * 2;
      if (line.cites != null && !_cited.contains(line.cites)) score += .5;
      if (score > bestScore) {
        bestScore = score;
        best = line;
        bestKey = key;
      }
    }
    if (best != null) _used.add(bestKey);
    return best;
  }

  ScriptLine? _question() {
    for (final (i, q) in script.questions.indexed) {
      if (!_used.contains('q$i')) {
        _used.add('q$i');
        return q;
      }
    }
    return null;
  }

  String _label(Decision d) => verdictWord(file.category, d).toLowerCase();

  /// The opposing juror closest to changing their mind.
  String? _target(Decision playerSide) {
    String? best;
    var bestGap = double.infinity;
    for (final j in _sims) {
      if (leanOf(j.id) == playerSide) continue;
      final firm = _firmness[personaForJuror(j.id)?.id] ?? 2.0;
      final gap = firm - ((_sway[j.id] as num?)?.toDouble() ?? 0);
      if (gap < bestGap) {
        bestGap = gap;
        best = j.id;
      }
    }
    return best;
  }

  /// How the room answers a message from the player. [stance] is the side
  /// the player took in their first vote.
  List<Beat> respond(RoomMessage message, Decision? stance) {
    _s['nudges'] = 0;
    final said = message.body.toLowerCase();
    final cites = message.exhibitId;
    final firstCite = cites != null && !_cited.contains(cites);
    if (cites != null && firstCite) _cited.add(cites);
    final beats = <Beat>[];
    if (stance == null || _sims.isEmpty) return beats;
    final opposed = other(stance);

    // Evidence for the player's side moves the most open opposing juror.
    var weight = 0.0;
    if (cites != null) {
      weight += script.favors[cites] == stance
          ? (firstCite ? 1.0 : .4)
          : (script.favors.isEmpty && firstCite ? .6 : .2);
    }
    final length = message.body.trim().length;
    weight += length >= 90 ? .5 : (length >= 40 ? .25 : 0);
    if ((script.points[stance] ?? const []).any(
      (l) => l.keys.any((k) => _mentions(said, k)),
    )) {
      weight += .25;
    }
    final target = _target(stance);
    String? turned;
    if (target != null && weight > 0) {
      final sway = ((_sway[target] as num?)?.toDouble() ?? 0) + weight;
      _sway[target] = sway;
      if (sway >= (_firmness[personaForJuror(target)?.id] ?? 2.0)) {
        _leans[target] = stance.name;
        turned = target;
        // Remembered so the result can credit the player who moved them.
        _s['won'] = [...won, target];
      }
    }

    if (turned != null) {
      final persona = personaForJuror(turned);
      final line = persona == null ? null : script.turns[persona.id];
      beats.add(
        _say(
          turned,
          line ??
              'You have moved me. That is enough doubt for me to change my vote to ${_label(stance)}.',
          replyTo: message.id,
          note: 'Changed their mind',
          reaction: Reaction.point,
          line: persona == null ? null : 't:${persona.id}',
        ),
      );
      final holdout = _speaker(opposed, except: turned);
      if (holdout != null && _random.nextDouble() < .6) {
        final p = _point(opposed, said, cites);
        if (p != null) {
          beats.add(
            _say(holdout, p.text, cites: p.cites, replyTo: beats.last.id),
          );
        }
      }
      return beats;
    }

    final pusher = _speaker(opposed);
    if (pusher != null) {
      final p = _point(opposed, said, cites);
      if (p != null) {
        beats.add(_say(pusher, p.text, cites: p.cites, replyTo: message.id));
      }
    }
    final ally = _speaker(stance, except: pusher);
    if (ally != null && (beats.isEmpty || _random.nextDouble() < .55)) {
      final p = _point(stance, said, cites);
      if (p != null) {
        beats.add(
          _say(
            ally,
            p.text,
            cites: p.cites,
            replyTo: beats.isEmpty ? message.id : beats.last.id,
            reaction: beats.isEmpty ? Reaction.agree : null,
          ),
        );
      }
    }
    if (beats.isEmpty) {
      final q = _question();
      final seat = _speaker(opposed) ?? _speaker(stance);
      if (seat != null) {
        beats.add(
          q == null
              ? _say(
                  seat,
                  pusher == null
                      ? 'We seem to agree. So what is the strongest point against us?'
                      : 'Say more. Which exhibit would change your mind, if any?',
                  replyTo: message.id,
                )
              : _say(seat, q.text, cites: q.cites),
        );
      }
    }
    return beats;
  }

  /// A prompt when the room has gone quiet, at most twice between messages
  /// from the player.
  Beat? nudge() {
    final count = _s['nudges'] as int? ?? 0;
    if (count >= 2 || _sims.isEmpty) return null;
    _s['nudges'] = count + 1;
    final q = _question();
    final pool = [
      for (final j in _sims)
        if (j.id != _last) j.id,
    ];
    final seat = (pool.isEmpty
        ? [_sims.first.id]
        : pool)[_random.nextInt(pool.isEmpty ? 1 : pool.length)];
    return q == null
        ? _say(
            seat,
            '$playerName, you have been quiet. Which exhibit is doing the most work for you?',
          )
        : _say(seat, q.text, cites: q.cites);
  }
}

/// The verdict word for a category, as the vote buttons show it.
String verdictWord(String category, Decision d) => category == 'Civil'
    ? (d == Decision.responsible ? 'Liable' : 'Not liable')
    : (d == Decision.responsible ? 'Guilty' : 'Not guilty');
