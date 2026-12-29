import 'package:flutter_test/flutter_test.dart';
import 'package:mpaint/mpaint.dart';
import 'package:mpaint_studio/src/layer_comps.dart';

MPaintLayer layer(int id, String name, {bool visible = true, double opacity = 1}) =>
    MPaintLayer(id: id, name: name, opacity: opacity, visible: visible, blend: MPaintBlendMode.normal, tiles: 0);

void main() {
  test('a comp matches layers by name first, then by place', () {
    final comp = LayerComp.of('Night', [
      layer(1, 'Sky', visible: false),
      layer(2, 'Ink'),
      layer(3, 'Colour', opacity: 0.4),
    ]);
    // A new layer was added at the bottom and "Ink" moved up: names still match.
    final now = [layer(10, 'Paper'), layer(11, 'Sky'), layer(12, 'Colour'), layer(13, 'Ink')];
    final m = comp.matchTo(now);
    expect(m[11]!.visible, isFalse);
    expect(m[12]!.opacity, 0.4);
    expect(m[13]!.name, 'Ink');
    expect(m.containsKey(10), isFalse, reason: 'a layer the comp never saw stays as it is');
    // Renamed layers fall back to their place.
    final renamed = [layer(20, 'Back'), layer(21, 'Lines'), layer(22, 'Fill')];
    expect(comp.matchTo(renamed)[20]!.visible, isFalse);
  });

  test('notes keep comps and keys they do not know', () {
    final n = DrawingNotes.parse('{"future":{"pages":3}}');
    n.comps = [
      LayerComp.of('A', [layer(1, 'Ink')]),
    ];
    final back = DrawingNotes.parse(n.encode());
    expect(back.comps.single.name, 'A');
    expect(back.comps.single.layers.single.name, 'Ink');
    expect(back['future'], {'pages': 3});
    expect(DrawingNotes.parse('not json').comps, isEmpty);
    expect(DrawingNotes.parse('').comps, isEmpty);
    expect(DrawingNotes.parse('{"comps":[{"name":1},{"name":"ok","layers":[{"bad":true}]}]}').comps.single.name, 'ok');
  });
}
