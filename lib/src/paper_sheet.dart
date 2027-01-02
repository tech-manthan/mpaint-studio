import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';

import 'l10n.dart';
import 'theme.dart';
import 'ui.dart';

/// The paper a drawing is on, as kept with the drawing: which surface and
/// how strongly brushes pick it up. Plain means no paper texture.
class PaperChoice {
  const PaperChoice(this.paper, this.strength);
  const PaperChoice.plain() : paper = null, strength = 0;

  /// Null for plain paper.
  final MPaintPaper? paper;
  final double strength;

  bool get isPlain => paper == null || strength <= 0;

  static PaperChoice fromNotes(Object? v) {
    if (v is! Map) return const PaperChoice.plain();
    final name = v['kind'], s = v['strength'];
    final paper = MPaintPaper.values.where((p) => p.name == name).firstOrNull;
    if (paper == null || s is! num) return const PaperChoice.plain();
    return PaperChoice(paper, s.toDouble().clamp(0.0, 1.0));
  }

  Object? toNotes() => isPlain ? null : {'kind': paper!.name, 'strength': strength};

  void applyTo(MPaintCanvas canvas) {
    canvas.setPaper(paper ?? MPaintPaper.fine, isPlain ? 0 : strength);
  }
}

/// Picks the paper: plain, or a surface brushes catch on, and under More
/// how strongly.
class PaperSheet extends StatelessWidget {
  const PaperSheet({super.key, required this.choice, required this.onChanged, this.advanced = false, this.onClose});
  final PaperChoice choice;
  final ValueChanged<PaperChoice> onChanged;
  final bool advanced;
  final VoidCallback? onClose;

  static const kinds = [
    (null, 'Plain', 'Strokes are smooth, as before'),
    (MPaintPaper.fine, 'Drawing paper', 'A light tooth that pencils and chalk catch on'),
    (MPaintPaper.smooth, 'Smooth card', 'Almost no texture, for clean inks'),
    (MPaintPaper.rough, 'Rough watercolour', 'Big soft bumps that paint skips over'),
    (MPaintPaper.canvas, 'Canvas', 'A woven cloth, for paintings'),
    (MPaintPaper.sanded, 'Sanded pastel paper', 'A fine gritty surface for pastels'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(tr('Paper'), onClose: onClose),
        RadioGroup<int>(
          groupValue: choice.isPlain ? 0 : kinds.indexWhere((k) => k.$1 == choice.paper),
          onChanged: (i) {
            if (i == null) return;
            final paper = kinds[i].$1;
            onChanged(
              paper == null ? const PaperChoice.plain() : PaperChoice(paper, choice.isPlain ? 0.5 : choice.strength),
            );
          },
          child: Column(
            children: [
              for (final (i, (_, name, sub)) in kinds.indexed)
                RadioListTile<int>(
                  key: Key('paper $i'),
                  value: i,
                  dense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  title: Text(tr(name), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  subtitle: Text(tr(sub), style: TextStyle(fontSize: 12, color: c.text2)),
                ),
            ],
          ),
        ),
        if (!choice.isPlain && advanced)
          LabeledSlider(
            label: tr('How much it shows'),
            value: choice.strength,
            min: 0.1,
            max: 1,
            text: '${(choice.strength * 100).round()}%',
            onChanged: (v) => onChanged(PaperChoice(choice.paper, v)),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            tr('The paper shows in new strokes, not in what is already drawn.'),
            style: TextStyle(fontSize: 12, color: c.text2),
          ),
        ),
      ],
    );
  }
}
