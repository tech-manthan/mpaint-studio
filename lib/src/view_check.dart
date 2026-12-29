import 'package:material_ui/material_ui.dart';

import 'l10n.dart';
import 'theme.dart';
import 'ui.dart';

/// Ways to look at the drawing as other people, or a print in grey, would
/// see it. Only the screen changes; the drawing doesn't.
enum ViewCheck {
  none('Normal colours', 'As you see it now'),
  grey('Greyscale', 'Light and dark only, to check values'),
  protan('Red-blind (protanopia)', 'About 1 in 100 men see reds dark and dull'),
  deutan('Green-blind (deuteranopia)', 'The most common: reds and greens look alike'),
  tritan('Blue-blind (tritanopia)', 'Rare: blues and greens, yellows and pinks mix up');

  const ViewCheck(this.title, this.sub);
  final String title, sub;

  /// The colour matrix for [ColorFilter.matrix], or null for [none].
  /// Colour-blind matrices are Machado, Oliveira and Fernandes (2009) at
  /// full strength.
  List<double>? get matrix => switch (this) {
    ViewCheck.none => null,
    ViewCheck.grey => _rows([0.2126, 0.7152, 0.0722], [0.2126, 0.7152, 0.0722], [0.2126, 0.7152, 0.0722]),
    ViewCheck.protan => _rows([0.152286, 1.052583, -0.204868], [0.114503, 0.786281, 0.099216], [
      -0.003882,
      -0.048116,
      1.051998,
    ]),
    ViewCheck.deutan => _rows([0.367322, 0.860646, -0.227968], [0.280085, 0.672501, 0.047413], [
      -0.011820,
      0.042940,
      0.968881,
    ]),
    ViewCheck.tritan => _rows([1.255528, -0.076749, -0.178779], [-0.078411, 0.930809, 0.147602], [
      0.004733,
      0.691367,
      0.303900,
    ]),
  };

  static List<double> _rows(List<double> r, List<double> g, List<double> b) => [
    ...r,
    0,
    0,
    ...g,
    0,
    0,
    ...b,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ];

  /// Applies the matrix to one colour, for tests and the colour panel.
  Color apply(Color c) {
    final m = matrix;
    if (m == null) return c;
    double ch(int row) => (m[row * 5] * c.r + m[row * 5 + 1] * c.g + m[row * 5 + 2] * c.b).clamp(0.0, 1.0);
    return Color.from(alpha: c.a, red: ch(0), green: ch(1), blue: ch(2));
  }
}

/// Picks a [ViewCheck].
class ViewCheckSheet extends StatelessWidget {
  const ViewCheckSheet({super.key, required this.value, required this.onChanged, this.onClose, this.onPrint});
  final ViewCheck value;

  /// Opens the print preview.
  final VoidCallback? onPrint;
  final ValueChanged<ViewCheck> onChanged;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(tr('Check the colours'), onClose: onClose),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            tr('Only the screen changes. The drawing and what you share stay the same.'),
            style: TextStyle(fontSize: 13, color: c.text2),
          ),
        ),
        RadioGroup<ViewCheck>(
          groupValue: value,
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
          child: Column(
            children: [
              for (final v in ViewCheck.values)
                RadioListTile<ViewCheck>(
                  value: v,
                  dense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  title: Text(tr(v.title), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  subtitle: Text(tr(v.sub), style: TextStyle(fontSize: 12, color: c.text2)),
                ),
            ],
          ),
        ),
        if (onPrint != null) ...[
          const SizedBox(height: 8),
          StudioButton('Print preview (CMYK)', kind: StudioButtonKind.soft, icon: 'print', onPressed: onPrint),
        ],
      ],
    );
  }
}
