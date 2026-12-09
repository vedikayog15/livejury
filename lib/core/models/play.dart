import 'models.dart';

/// One of the five simulated jurors. Each argues in a recognisable way, so a
/// demo room sounds like five different people rather than one voice.
class Persona {
  const Persona(this.id, this.name, this.role, this.blurb);
  final String id, name, role, blurb;
  String get first => name.split(' ').first;
}

/// Seat order matters: a demo room seats them in this order, as `sim-0`…`sim-4`.
const personas = [
  Persona(
    'maya',
    'Maya Reed',
    'The Skeptic',
    'Separates what an exhibit shows from what people assume.',
  ),
  Persona(
    'theo',
    'Theo Brooks',
    'The Timekeeper',
    'Argues from the timeline: order, minutes and gaps.',
  ),
  Persona(
    'imani',
    'Imani Gray',
    'The Empath',
    'Reads people: motive, habit and what someone would plausibly do.',
  ),
  Persona(
    'sam',
    'Sam Rivera',
    'The Devil’s Advocate',
    'Takes the less popular side to test it.',
  ),
  Persona(
    'noor',
    'Noor Patel',
    'The Engineer',
    'Trusts physical facts and how systems really work.',
  ),
];

Persona? personaById(String? id) {
  for (final p in personas) {
    if (p.id == id) return p;
  }
  return null;
}

/// The persona sitting in a simulated seat, whose id is `sim-<seat>`.
Persona? personaForJuror(String jurorId) {
  final seat = int.tryParse(jurorId.replaceFirst('sim-', ''));
  if (!jurorId.startsWith('sim-') || seat == null) return null;
  return seat >= 0 && seat < personas.length ? personas[seat] : null;
}

String simSeatFor(String personaId) =>
    'sim-${personas.indexWhere((p) => p.id == personaId)}';

Decision? _side(Object? v) => switch (v) {
  'responsible' => Decision.responsible,
  'notResponsible' => Decision.notResponsible,
  _ => null,
};

Decision other(Decision d) =>
    d == Decision.responsible ? Decision.notResponsible : Decision.responsible;

/// A line a simulated juror can say in the room.
class ScriptLine {
  const ScriptLine(
    this.text, {
    this.by,
    this.cites,
    this.reply,
    this.keys = const [],
  });
  final String text;

  /// The persona who says it, for lines written for one juror.
  final String? by;

  /// The exhibit it refers to, shown as a citation card.
  final String? cites;

  /// For openers: the index of the earlier opener this one answers.
  final int? reply;

  /// Words a player might use when making this point.
  final List<String> keys;

  factory ScriptLine.fromJson(Map<String, dynamic> j) => ScriptLine(
    j['text'] as String,
    by: j['by'] as String?,
    cites: j['cites'] as String?,
    reply: (j['reply'] as num?)?.toInt(),
    keys: List<String>.from(j['keys'] ?? const []),
  );
  Map<String, dynamic> toJson() => {
    if (by != null) 'by': by,
    'text': text,
    if (cites != null) 'cites': cites,
    if (reply != null) 'reply': reply,
    if (keys.isNotEmpty) 'keys': keys,
  };
}

/// How the simulated jurors discuss one case: where each starts, which way
/// each exhibit cuts, and what they can say for either side.
class RoomScript {
  const RoomScript({
    required this.leans,
    required this.favors,
    required this.openers,
    required this.points,
    required this.questions,
    required this.turns,
  });
  final Map<String, Decision> leans, favors;
  final List<ScriptLine> openers, questions;
  final Map<Decision, List<ScriptLine>> points;

  /// What each persona says when they change their mind.
  final Map<String, String> turns;

  factory RoomScript.fromJson(Map<String, dynamic> j) {
    Map<String, Decision> sides(Object? raw) => {
      for (final e in Map<String, dynamic>.from(raw as Map? ?? {}).entries)
        if (_side(e.value) != null) e.key: _side(e.value)!,
    };
    List<ScriptLine> lines(Object? raw) => [
      for (final l in raw as List? ?? const [])
        ScriptLine.fromJson(Map<String, dynamic>.from(l)),
    ];
    final points = Map<String, dynamic>.from(j['points'] as Map? ?? {});
    return RoomScript(
      leans: sides(j['leans']),
      favors: sides(j['favors']),
      openers: lines(j['openers']),
      points: {
        Decision.responsible: lines(points['responsible']),
        Decision.notResponsible: lines(points['notResponsible']),
      },
      questions: lines(j['questions']),
      turns: Map<String, String>.from(j['turns'] as Map? ?? {}),
    );
  }
  Map<String, dynamic> toJson() => {
    'leans': {for (final e in leans.entries) e.key: e.value.name},
    'favors': {for (final e in favors.entries) e.key: e.value.name},
    'openers': [for (final l in openers) l.toJson()],
    'points': {
      for (final e in points.entries)
        e.key.name: [for (final l in e.value) l.toJson()],
    },
    'questions': [for (final l in questions) l.toJson()],
    'turns': turns,
  };
}

/// One juror's objection in The Holdout, and the sentence that answers it.
class Challenge {
  const Challenge({
    required this.by,
    required this.claim,
    required this.won,
    required this.why,
    this.answer,
    this.quote,
  });
  final String by, claim, won, why;

  /// The exhibit that answers the claim. Null when the claim is fair and the
  /// honest reply is to concede it.
  final String? answer;

  /// The words in [answer] that answer the claim; always inside one sentence.
  final String? quote;
  bool get concede => answer == null;

  /// Whether a tapped sentence of an exhibit answers this challenge.
  bool answeredBy(String exhibitId, String sentence) =>
      !concede && exhibitId == answer && sentence.contains(quote!);

  factory Challenge.fromJson(Map<String, dynamic> j) => Challenge(
    by: j['by'] as String,
    claim: j['claim'] as String,
    won: j['won'] as String,
    why: j['why'] as String,
    answer: j['answer'] as String?,
    quote: j['quote'] as String?,
  );
  Map<String, dynamic> toJson() => {
    'by': by,
    'claim': claim,
    'answer': answer,
    'quote': quote,
    'won': won,
    'why': why,
  };
}

/// The solo game for a case: five objections for each verdict a player can
/// give. The objections argue against the player's own call.
class Holdout {
  const Holdout(this.sides);
  final Map<Decision, List<Challenge>> sides;
  List<Challenge> facing(Decision vote) => sides[vote] ?? const [];
  factory Holdout.fromJson(Map<String, dynamic> j) => Holdout({
    for (final d in Decision.values)
      d: [
        for (final c in j[d.name] as List? ?? const [])
          Challenge.fromJson(Map<String, dynamic>.from(c)),
      ],
  });
  Map<String, dynamic> toJson() => {
    for (final e in sides.entries)
      e.key.name: [for (final c in e.value) c.toJson()],
  };
}

/// How a Holdout went: jurors won over, answers right out of answers given,
/// and whether the one fair objection was conceded.
class HoldoutScore {
  const HoldoutScore({
    required this.persuaded,
    required this.jurors,
    required this.right,
    required this.tried,
    required this.fair,
    this.first,
  });
  final int persuaded, jurors, right, tried;
  final bool fair;

  /// The call the player defended, which their final verdict may revise.
  final Decision? first;

  /// Three stars for the whole room, two for most of it, one for anyone.
  int get stars => persuaded >= jurors
      ? 3
      : persuaded >= 3
      ? 2
      : persuaded >= 1
      ? 1
      : 0;
  Map<String, dynamic> toJson() => {
    'persuaded': persuaded,
    'jurors': jurors,
    'right': right,
    'tried': tried,
    'fair': fair,
    'stars': stars,
    if (first != null) 'first': first!.name,
  };
  static HoldoutScore? fromJson(Map<String, dynamic>? j) {
    if (j == null || j['persuaded'] is! num) return null;
    int n(String k) => (j[k] as num?)?.toInt() ?? 0;
    return HoldoutScore(
      persuaded: n('persuaded'),
      jurors: n('jurors') == 0 ? 5 : n('jurors'),
      right: n('right'),
      tried: n('tried'),
      fair: j['fair'] == true,
      first: _side(j['first']),
    );
  }
}

/// Splits exhibit text into the sentences a player can tap. A sentence ends at
/// a line break, or at . ! or ? (with any closing quote) before a space. The
/// case-stock validator uses the same rule, so every authored quote lies
/// inside exactly one of these.
List<String> sentencesOf(String content) {
  const ends = '.!?', closers = '”’")';
  final out = <String>[];
  for (final line in content.split('\n')) {
    final buf = StringBuffer();
    var i = 0;
    while (i < line.length) {
      final ch = line[i];
      buf.write(ch);
      if (ends.contains(ch)) {
        var j = i + 1;
        while (j < line.length && closers.contains(line[j])) {
          buf.write(line[j]);
          j++;
        }
        if (j >= line.length || line[j].trim().isEmpty) {
          final s = buf.toString().trim();
          if (s.isNotEmpty) out.add(s);
          buf.clear();
        }
        i = j;
        continue;
      }
      i++;
    }
    final rest = buf.toString().trim();
    if (rest.isNotEmpty) out.add(rest);
  }
  return out;
}
