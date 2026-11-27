import 'package:flutter/material.dart';
import '../../core/models/models.dart';
import '../../core/state/jury_controller.dart';
import '../../design/tokens.dart';
import '../../design/widgets/jury_widgets.dart';
import '../home/home_screen.dart';

/// The whole case library in its own tab, so the lobby can stay about today.
class CasesScreen extends StatefulWidget {
  const CasesScreen({super.key});
  @override
  State<CasesScreen> createState() => _CasesScreenState();
}

class _CasesScreenState extends State<CasesScreen> {
  static const _filters = ['All', 'Criminal', 'Civil', 'Daily'];
  String _filter = 'All';

  bool _matches(CaseFile c) => switch (_filter) {
    'Daily' => c.dailyReleaseDate != null,
    'All' => true,
    _ => c.category == _filter,
  };

  @override
  Widget build(BuildContext context) {
    final s = JuryScope.of(context);
    final files = s.cases.where(_matches).toList();
    final expanded = JSpace.isExpanded(context);
    return JuryPage(
      tab: 1,
      back: false,
      wide: expanded,
      title: 'Cases',
      actions: [
        TextButton.icon(
          onPressed: () => showHowToPlay(context),
          icon: const Icon(Icons.help_outline_rounded, size: 18),
          label: const Text('How to play'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 18),
          const Eyebrow('The case collection'),
          const SizedBox(height: 10),
          Text('Small details.\nDifferent stories.', style: JType.display(36)),
          const SizedBox(height: 10),
          Text(
            '${s.cases.length} fictional cases. Play any with a jury, or decide alone.',
            style: const TextStyle(color: JColors.muted, height: 1.6),
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in _filters)
                ChoiceChip(
                  label: Text(f),
                  selected: _filter == f,
                  onSelected: (_) => setState(() => _filter = f),
                  showCheckmark: false,
                  selectedColor: JColors.ink,
                  backgroundColor: JColors.surface,
                  labelStyle: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _filter == f ? JColors.surface : JColors.muted,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                    side: BorderSide.none,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          if (files.isEmpty)
            const EmptyState(
              title: 'Nothing here yet.',
              body: 'A new daily case arrives every morning.',
              icon: Icons.folder_open_outlined,
            )
          else if (expanded)
            // Two columns on a laptop; each row keeps its natural height.
            LayoutBuilder(
              builder: (context, c) => Wrap(
                spacing: 16,
                runSpacing: 14,
                children: [
                  for (final file in files)
                    SizedBox(
                      width: (c.maxWidth - 16) / 2,
                      child: CaseRow(file: file),
                    ),
                ],
              ),
            )
          else
            for (final file in files)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: CaseRow(file: file),
              ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
