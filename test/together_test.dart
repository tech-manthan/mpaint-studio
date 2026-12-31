import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';
import 'package:mpaint_studio/src/pad_link.dart';
import 'package:mpaint_studio/src/together.dart';

final _skip = Platform.environment['MPAINT_FFI_LIB'] == null ? 'needs MPAINT_FFI_LIB' : null;

void main() {
  test('ops go through JSON and back', () {
    final ops = <TogetherOp>[
      StrokeOp(
        layer: 2,
        brush: BrushSettings.preset(BrushPreset.ink),
        color: const Color(0xFF123456),
        erase: true,
        wet: 0.5,
        cloneFrom: const Offset(3, 4),
        samples: Float32List.fromList([1, 2, 1, 0, 0, 0, 0]),
      ),
      const FillOp(layer: 1, at: Offset(5, 6), color: Color(0xFF00FF00), tolerance: 10, allLayers: false),
      const LayerOp(3),
      const HistoryOp(redo: true),
    ];
    for (final op in ops) {
      final back = TogetherOp.fromJson(op.toJson());
      expect(back.runtimeType, op.runtimeType);
      expect(back!.toJson(), op.toJson());
    }
    expect(
      TogetherOp.fromJson({
        't': 'stroke',
        'p': [1, 2, 3],
        'b': {},
      }),
      isNull,
      reason: 'samples come in sevens',
    );
    expect(TogetherOp.fromJson('nope'), isNull);
  });

  test('two canvases on one link end up the same', () async {
    final engine = MPaintEngine.init();
    final a = engine.newCanvas(width: 200, height: 120), b0 = engine.newCanvas(width: 10, height: 10);
    addTearDown(() {
      a.dispose();
      b0.dispose();
      engine.dispose();
    });
    final dir = Directory.systemTemp.createTempSync('mpaint-together-test');
    addTearDown(() => dir.deleteSync(recursive: true));
    a.addLayer();
    final host = TogetherHost(
      drawing: () async {
        final f = '${dir.path}/a.mpaint';
        await a.save(f);
        return File(f).readAsBytes();
      },
      code: '4321',
    );
    await host.start();
    addTearDown(host.stop);
    final at = PadHostInfo('127.0.0.1', host.boundPort, 'here');
    await expectLater(TogetherGuest.join(at, '1111'), throwsA(TogetherProblem.wrongCode));
    final guest = await TogetherGuest.join(at, '4321', name: 'Asha');
    addTearDown(guest.stop);
    final file = Completer<Uint8List>();
    guest.onDrawing = (f) => file.isCompleted ? null : file.complete(f);
    for (final f in guest.takeEarlyFiles()) {
      if (!file.isCompleted) file.complete(f);
    }
    final bytes = await file.future.timeout(const Duration(seconds: 5));
    File('${dir.path}/b.mpaint').writeAsBytesSync(bytes);
    final b = await engine.openCanvas('${dir.path}/b.mpaint');
    addTearDown(b.dispose);
    expect((b.width, b.height, b.layers.length), (200, 120, a.layers.length));
    expect(host.partner.value, 'Asha');
    // A second person can't join.
    await expectLater(TogetherGuest.join(at, '4321'), throwsA(TogetherProblem.busy));

    final ra = TogetherRecorder(a, host.send), rb = TogetherRecorder(b, guest.send);
    a.editListener = ra;
    b.editListener = rb;
    host.onOp = (op) => ra.apply(op, () {});
    guest.onOp = (op) => rb.apply(op, () {});
    Future<void> settle() async {
      for (var i = 0; i < 40; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
        a.stats;
        b.stats;
      }
    }

    a
      ..setBrush(BrushSettings.preset(BrushPreset.ink).copyWith(radius: 6))
      ..color = const Color(0xFFCC0000);
    final top = a.layers.last.id;
    a.beginStroke(layer: top);
    a.pushSamples(
      Float32List.fromList([
        for (var i = 0; i < 20; i++) ...[20.0 + i * 8, 60, 1, 0, 0, i * 8.0, 0],
      ]),
    );
    a.endStroke();
    await settle();
    b.color = const Color(0xFF0000CC);
    b.fill(const Offset(5, 5), layer: b.layers.first.id);
    b.addLayer();
    await settle();
    expect(a.layers.length, b.layers.length);
    final pa = a.snapshot(), pb = b.snapshot();
    var differ = 0;
    for (var i = 0; i < pa.length; i++) {
      if ((pa[i] - pb[i]).abs() > 6) differ++;
    }
    expect(differ, lessThan(pa.length ~/ 500), reason: 'the two drawings match');
    // The red line and the blue fill are on both.
    final mid = (60 * 200 + 100) * 4;
    expect(pb[mid], greaterThan(150));
    expect(pa[(5 * 200 + 5) * 4 + 2], greaterThan(150));
    // Undo on one side undoes the newest step on both.
    a.undo();
    await settle();
    expect((a.layers.length, b.layers.length), (2, 2));
  }, skip: _skip);
}
