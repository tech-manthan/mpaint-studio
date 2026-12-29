import 'package:material_ui/material_ui.dart';

import 'l10n.dart';
import 'theme.dart';
import 'ui.dart';

/// Something the app can do, found by name in [ToolSearch].
class StudioCommand {
  const StudioCommand(this.label, this.section, this.run, {this.words = const [], this.keys});

  /// What it is called, as in the menus (translated when shown).
  final String label;

  /// Where it lives, like Tools, Layer or Settings.
  final String section;

  /// Other words people may type for it.
  final List<String> words;

  /// Its keyboard shortcut, shown beside it on computers.
  final String? keys;
  final VoidCallback run;
}

/// How well [query] fits [c]: 0 means not at all; higher is better.
int matchScore(StudioCommand c, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return 1;
  final label = tr(c.label).toLowerCase(), english = c.label.toLowerCase();
  final others = [tr(c.section).toLowerCase(), ...c.words.map((w) => w.toLowerCase())];
  var score = 0;
  for (final part in q.split(RegExp(r'\s+'))) {
    int best = 0;
    for (final name in [label, english]) {
      if (name.startsWith(part)) {
        best = best < 30 ? 30 : best;
      } else if (name.split(RegExp(r'[\s,()…]+')).any((w) => w.startsWith(part))) {
        best = best < 20 ? 20 : best;
      } else if (name.contains(part)) {
        best = best < 10 ? 10 : best;
      }
    }
    if (best == 0 && others.any((w) => w.contains(part))) best = 5;
    if (best == 0) return 0;
    score += best;
  }
  return score;
}

/// A search box over every tool, panel, brush and setting. Picking one
/// closes the search and returns it; the caller runs it.
class ToolSearch extends StatefulWidget {
  const ToolSearch({super.key, required this.commands});
  final List<StudioCommand> commands;

  @override
  State<ToolSearch> createState() => _ToolSearchState();
}

class _ToolSearchState extends State<ToolSearch> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  List<StudioCommand> get _found {
    final q = _query.text;
    final scored = [
      for (final (i, c) in widget.commands.indexed)
        if (matchScore(c, q) case final s when s > 0) (s, i, c),
    ]..sort((a, b) => a.$1 != b.$1 ? b.$1.compareTo(a.$1) : a.$2.compareTo(b.$2));
    return [for (final (_, _, c) in scored.take(60)) c];
  }

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final found = _found;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _query,
          autofocus: true,
          textInputAction: TextInputAction.go,
          decoration: InputDecoration(
            hintText: tr('Find a tool, brush or setting'),
            prefixIcon: Padding(
              padding: const EdgeInsets.all(12),
              child: StudioIcon('search', size: 20, color: c.text2),
            ),
            filled: true,
            fillColor: c.raise,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
          ),
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) {
            if (found.isNotEmpty) Navigator.pop(context, found.first);
          },
        ),
        const SizedBox(height: 8),
        Flexible(
          child: found.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    tr('Nothing by that name. Try another word, like blur, grid or layer.'),
                    style: TextStyle(color: c.text2),
                  ),
                )
              : ListView.builder(
                  shrinkWrap: true,
                  itemCount: found.length,
                  itemBuilder: (context, i) {
                    final cmd = found[i];
                    return ListTile(
                      dense: true,
                      title: Text(tr(cmd.label)),
                      subtitle: Text(tr(cmd.section), style: TextStyle(color: c.text2, fontSize: 12)),
                      trailing: cmd.keys == null
                          ? null
                          : Text(cmd.keys!, style: TextStyle(color: c.text2, fontSize: 12)),
                      onTap: () => Navigator.pop(context, cmd),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
