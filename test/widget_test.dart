import 'package:flutter_test/flutter_test.dart';
import 'package:mpaint_studio/main.dart';

void main() {
  testWidgets('says so when the engine is missing', (tester) async {
    await tester.pumpWidget(const MPaintStudioApp());
    expect(find.textContaining('MPaint could not start'), findsOneWidget);
  });
}
