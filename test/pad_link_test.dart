import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpaint_studio/src/pad_link.dart';
import 'package:mpaint_studio/src/pad_page.dart';
import 'package:mpaint_studio/src/theme.dart';

void main() {
  test('a pad links with the right code, sends strokes and gets pictures', () async {
    final strokes = <(int, List<double>)>[];
    var undos = 0;
    final host = PadHost(
      canvasSize: () => const Size(800, 600),
      onStroke: (ph, s) => strokes.add((ph, s)),
      onUndo: () => undos++,
      onRedo: () {},
      preview: () async => Uint8List.fromList([137, 80, 78, 71]),
      code: '4821',
    );
    await host.start();
    expect(host.state.value, PadHostState.waiting);
    final at = PadHostInfo('127.0.0.1', host.boundPort, 'here');
    // A wrong code is turned away.
    await expectLater(
      PadClient.connect(at, '1111'),
      throwsA(isA<PadLinkError>().having((e) => e.problem, 'problem', PadLinkProblem.wrongCode)),
    );
    final pad = await PadClient.connect(at, '4821', name: 'Phone');
    expect(pad.canvasSize.value, const Size(800, 600));
    // Only one pad at a time.
    await expectLater(
      PadClient.connect(at, '4821'),
      throwsA(isA<PadLinkError>().having((e) => e.problem, 'problem', PadLinkProblem.busy)),
    );
    pad.stroke(0, [0.5, 0.25, 1, 0, 0, 0, 0]);
    pad.stroke(2, const []);
    pad.undo();
    for (var i = 0; i < 50 && (strokes.length < 2 || undos == 0 || pad.picture.value == null); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(strokes.first.$1, 0);
    expect(strokes.first.$2.take(2), [0.5, 0.25]);
    expect(strokes.last.$1, 2);
    expect(undos, 1);
    expect(pad.picture.value, isNotNull);
    expect(host.pad.value, 'Phone');
    await pad.close();
    for (var i = 0; i < 50 && host.pad.value != null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(host.pad.value, isNull);
    await host.stop();
  });

  test('typed addresses', () {
    expect(PadClient.parse('192.168.1.20'), const PadHostInfo('192.168.1.20', PadLink.port, ''));
    expect(PadClient.parse(' 10.0.0.5:5000 ')!.port, 5000);
    expect(PadClient.parse('http://x'), isNull);
    expect(PadClient.parse('1.2.3.4:99999'), isNull);
  });

  testWidgets('the pad page finds computers and explains a wrong code', (tester) async {
    PadHostInfo? tried;
    await tester.pumpWidget(
      MaterialApp(
        theme: studioTheme(Brightness.light),
        home: PadConnectPage(
          search: () async => const [PadHostInfo('192.168.1.20', 47820, 'Studio Mac')],
          connect: (host, code, {name = ''}) async {
            tried = host;
            throw const PadLinkError(PadLinkProblem.wrongCode);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Studio Mac'), findsOneWidget);
    await tester.tap(find.text('Link and draw'));
    await tester.pumpAndSettle();
    expect(find.text('Type the four-digit code the computer shows.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('pad code')), '1234');
    await tester.tap(find.text('Link and draw'));
    await tester.pumpAndSettle();
    expect(tried?.name, 'Studio Mac');
    expect(find.textContaining('That code isn'), findsOneWidget);
  });
}
