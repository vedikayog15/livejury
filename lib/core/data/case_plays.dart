import 'dart:convert';
import '../models/models.dart';
import '../models/play.dart';
import 'core_plays.dart';

/// Scripts and Holdouts for the three original cases, which are compiled into
/// the app as constants and so cannot carry them in their payload.
final Map<String, ({RoomScript script, Holdout holdout})> _core = {
  for (final e in corePlayJson.entries)
    e.key: () {
      final j = jsonDecode(e.value) as Map<String, dynamic>;
      return (
        script: RoomScript.fromJson(Map<String, dynamic>.from(j['script'])),
        holdout: Holdout.fromJson(Map<String, dynamic>.from(j['holdout'])),
      );
    }(),
};

/// The case's own room script, or one improvised from its exhibits so that
/// every case, however it was written, gets a discussion.
RoomScript scriptFor(CaseFile c) =>
    c.script ?? _core[c.id]?.script ?? improvisedScript(c);

/// The Holdout for a case, when one was written. Cases without one keep the
/// classic solo form.
Holdout? holdoutFor(CaseFile c) {
  final h = c.holdout ?? _core[c.id]?.holdout;
  if (h == null) return null;
  final playable = Decision.values.every(
    (d) =>
        h.facing(d).isNotEmpty &&
        h
            .facing(d)
            .every(
              (ch) =>
                  ch.concede ||
                  c.evidence.any(
                    (e) =>
                        e.id == ch.answer &&
                        sentencesOf(
                          e.content,
                        ).any((s) => s.contains(ch.quote!)),
                  ),
            ),
  );
  return playable ? h : null;
}

/// A serviceable discussion built only from a case's exhibits, for cases
/// written before scripts existed.
RoomScript improvisedScript(CaseFile c) {
  final e = c.evidence;
  Exhibit at(int i) => e[i % e.length];
  List<String> keysOf(Exhibit x) => [
    for (final w in x.title.toLowerCase().split(RegExp(r'[^a-z0-9]+')))
      if (w.length > 3) w,
  ].take(4).toList();
  String clip(String s) => s.trim().endsWith('.') ? s.trim() : '${s.trim()}.';
  return RoomScript(
    leans: const {
      'maya': Decision.notResponsible,
      'theo': Decision.responsible,
      'imani': Decision.responsible,
      'sam': Decision.notResponsible,
      'noor': Decision.notResponsible,
    },
    favors: const {},
    openers: [
      ScriptLine(
        'Start with ${at(0).id}, ${at(0).title}. ${clip(at(0).summary)} That carries weight for me.',
        by: 'theo',
        cites: at(0).id,
      ),
      ScriptLine(
        'Careful with that. ${clip(at(0).caution)}',
        by: 'maya',
        reply: 0,
      ),
      ScriptLine(
        '${at(1).title} is where I keep landing. ${clip(at(1).summary)}',
        by: 'imani',
        cites: at(1).id,
      ),
      ScriptLine(
        'And ${at(2).id}: ${clip(at(2).caution)}',
        by: 'noor',
        cites: at(2).id,
      ),
      const ScriptLine(
        'Over to you. Where did your first vote land, and which exhibit carried it?',
        by: 'sam',
      ),
    ],
    points: {
      Decision.responsible: [
        for (final x in e)
          ScriptLine(
            '${x.title} matters more than we are admitting. ${clip(x.summary)}',
            cites: x.id,
            keys: keysOf(x),
          ),
      ],
      Decision.notResponsible: [
        for (final x in e)
          ScriptLine(
            'Read ${x.title} for what it cannot do. ${clip(x.caution)}',
            cites: x.id,
            keys: keysOf(x),
          ),
      ],
    },
    questions: [
      for (final x in e)
        ScriptLine(
          'What does ${x.title} prove on its own, without the rest of the file?',
          cites: x.id,
        ),
    ],
    turns: const {},
  );
}
