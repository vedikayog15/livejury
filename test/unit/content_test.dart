import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:live_jury_room/core/data/case_plays.dart';
import 'package:live_jury_room/core/data/demo_cases.dart';
import 'package:live_jury_room/core/data/mini_cases.dart';
import 'package:live_jury_room/core/models/models.dart';
import 'package:live_jury_room/core/models/play.dart';

/// The hand-written content: every Holdout must be playable, every room script
/// complete, and every mini well formed.
void main() {
  void checkPlay(CaseFile c) {
    final h = holdoutFor(c);
    expect(
      h,
      isNotNull,
      reason: '${c.id}: every quote must lie in one sentence',
    );
    for (final d in Decision.values) {
      final side = h!.facing(d);
      expect(side, hasLength(5), reason: '${c.id} ${d.name}');
      expect(side.where((x) => x.concede), hasLength(1), reason: c.id);
      expect(side.map((x) => x.by).toSet(), hasLength(5), reason: c.id);
      for (final x in side) {
        expect(personaById(x.by), isNotNull, reason: x.by);
      }
    }
    final s = scriptFor(c);
    expect(s.openers, hasLength(5), reason: c.id);
    expect(s.leans.keys.toSet(), personas.map((p) => p.id).toSet());
    for (final d in Decision.values) {
      expect(s.points[d]!.length, greaterThanOrEqualTo(8), reason: c.id);
    }
    expect(s.turns.keys.toSet(), personas.map((p) => p.id).toSet());
  }

  test('the original cases carry their plays', () {
    for (final c in demoCases) {
      checkPlay(c);
    }
  });

  test('every case in the weekly stock is complete and playable', () {
    final files = Directory('supabase/case_stock')
        .listSync()
        .whereType<File>()
        .where((f) => RegExp(r'\d{3}-[a-z0-9-]+\.json$').hasMatch(f.path))
        .toList();
    expect(files, isNotEmpty);
    final titles = <String>{...demoCases.map((c) => c.title)};
    for (final f in files) {
      final c = CaseFile.fromJson(jsonDecode(f.readAsStringSync()));
      expect(c.evidence, hasLength(4), reason: f.path);
      expect(titles.add(c.title), isTrue, reason: 'duplicate title ${c.title}');
      checkPlay(c);
    }
  });

  test('minis are unique, in order and well formed', () {
    expect(miniCases.map((m) => m.id).toSet(), hasLength(miniCases.length));
    expect(miniCases.map((m) => m.title).toSet(), hasLength(miniCases.length));
    for (final (i, m) in miniCases.indexed) {
      expect(m.id, 'm${(i + 1).toString().padLeft(2, '0')}');
      expect(m.clues, hasLength(2), reason: m.id);
      expect(['Civil', 'Criminal'], contains(m.category));
      expect(m.question.endsWith('?'), isTrue, reason: m.id);
    }
  });

  test('sentences split at line breaks and sentence ends, keeping quotes', () {
    expect(sentencesOf('21:32 — Key opens.\n“I saw it.” She left. Dr Rao'), [
      '21:32 — Key opens.',
      '“I saw it.”',
      'She left.',
      'Dr Rao',
    ]);
    expect(sentencesOf('9.5 metres away. Fine'), ['9.5 metres away.', 'Fine']);
  });
}
