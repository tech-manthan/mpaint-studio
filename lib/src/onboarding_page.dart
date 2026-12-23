import 'package:material_ui/material_ui.dart';

import 'settings.dart';
import 'theme.dart';
import 'ui.dart';
import 'l10n.dart';

/// Three steps on first start: welcome, pen or finger and hand, gestures.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key, required this.settings, required this.onDone});
  final AppSettings settings;
  final VoidCallback onDone;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  var _step = 0;

  void _finish() {
    widget.settings.onboarded = true;
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final s = widget.settings;
    Widget card({
      required bool on,
      required VoidCallback onTap,
      required String icon,
      required String title,
      required String sub,
    }) => Material(
      color: on ? c.accentSoft : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: on ? c.accent : c.line, width: 1.5),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            spacing: 14,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: c.raise, borderRadius: BorderRadius.circular(14)),
                alignment: Alignment.center,
                child: StudioIcon(icon),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 3,
                  children: [
                    Text(tr(title), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                    Text(tr(sub), style: TextStyle(fontSize: 13, color: c.text2, height: 1.35)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    Widget gesture(Widget mark, String title, String sub) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        spacing: 14,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(color: c.raise, borderRadius: BorderRadius.circular(16)),
            alignment: Alignment.center,
            child: DefaultTextStyle.merge(
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.accent),
              child: mark,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(tr(title), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                Text(tr(sub), style: TextStyle(fontSize: 13, color: c.text2)),
              ],
            ),
          ),
        ],
      ),
    );
    final steps = [
      Column(
        children: [
          const SizedBox(height: 100),
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(26)),
            child: CustomPaint(painter: _LogoPainter()),
          ),
          const SizedBox(height: 18),
          Text(
            tr('MPaint Studio'),
            style: TextStyle(fontFamily: titleFont, fontSize: 34, fontWeight: FontWeight.w700, letterSpacing: -0.3),
          ),
          const SizedBox(height: 18),
          Text(
            tr('Sketch, ink and paint on your phone, tablet or laptop. Your drawings stay on your device.'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 17, height: 1.45, color: c.text2),
          ),
        ],
      ),
      ListenableBuilder(
        listenable: s,
        builder: (context, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 60),
            Text(
              tr('How do you draw?'),
              style: TextStyle(fontFamily: titleFont, fontSize: 28, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(tr('You can change this any time in Settings.'), style: TextStyle(fontSize: 15, color: c.text2)),
            const SizedBox(height: 22),
            card(
              on: s.penOnly,
              onTap: () => s.penOnly = true,
              icon: 'pen',
              title: 'With a pen',
              sub: tr('Only the pen draws. Fingers move and zoom.'),
            ),
            const SizedBox(height: 10),
            card(
              on: !s.penOnly,
              onTap: () => s.penOnly = false,
              icon: 'hand',
              title: 'With my finger',
              sub: tr('Fingers draw. Two fingers move and zoom.'),
            ),
            const SectionLabel('I draw with my'),
            Segmented<bool>(
              items: const [(true, 'Left hand'), (false, 'Right hand')],
              value: s.leftHanded,
              onChanged: (v) => s.leftHanded = v,
            ),
          ],
        ),
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 60),
          Text(
            tr('Quick gestures'),
            style: TextStyle(fontFamily: titleFont, fontSize: 28, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(tr('Keep your eyes on the drawing.'), style: TextStyle(fontSize: 15, color: c.text2)),
          const SizedBox(height: 8),
          gesture(Text(tr('2')), 'Tap with two fingers', 'Undo'),
          gesture(Text(tr('3')), 'Tap with three fingers', 'Redo'),
          gesture(StudioIcon('move', size: 24, color: c.accent), 'Pinch and twist', 'Zoom and turn the canvas'),
          gesture(StudioIcon('dropper', size: 24, color: c.accent), 'Touch and hold', 'Pick a colour from the drawing'),
          gesture(Text(tr('4')), 'Tap with four fingers', 'Hide the bars for a clean view'),
        ],
      ),
    ];
    return Scaffold(
      backgroundColor: c.sheet,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned(
              right: 8,
              top: 8,
              child: TextButton(
                onPressed: _finish,
                child: Text(
                  tr('Skip'),
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.text2),
                ),
              ),
            ),
            Positioned.fill(
              bottom: 100,
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Center(
                  child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440), child: steps[_step]),
                ),
              ),
            ),
            Positioned(
              left: 24,
              right: 24,
              bottom: 28,
              child: Row(
                children: [
                  for (var i = 0; i < 3; i++)
                    Container(
                      width: i == _step ? 22 : 8,
                      height: 8,
                      margin: const EdgeInsets.only(right: 6),
                      decoration: BoxDecoration(
                        color: i == _step ? c.accent : c.line,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  const Spacer(),
                  if (_step > 0)
                    StudioButton('Back', kind: StudioButtonKind.ghost, onPressed: () => setState(() => _step--)),
                  const SizedBox(width: 8),
                  StudioButton(
                    _step == 2 ? 'Start drawing' : 'Next',
                    height: 52,
                    onPressed: _step == 2 ? _finish : () => setState(() => _step++),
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

class _LogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 96;
    final p = Path()
      ..moveTo(24 * k, 66 * k)
      ..cubicTo(30 * k, 40 * k, 38 * k, 28 * k, 44 * k, 44 * k)
      ..cubicTo(48 * k, 56 * k, 52 * k, 58 * k, 56 * k, 44 * k)
      ..cubicTo(62 * k, 26 * k, 70 * k, 30 * k, 72 * k, 52 * k);
    canvas.drawPath(
      p,
      Paint()
        ..color = StudioColors.paper
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7 * k
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_LogoPainter old) => false;
}
