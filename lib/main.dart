import 'package:material_ui/material_ui.dart';

import 'src/studio_page.dart';

void main() => runApp(const MPaintStudioApp());

class MPaintStudioApp extends StatelessWidget {
  const MPaintStudioApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'MPaint Studio',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorSchemeSeed: const Color(0xFFE76F51), brightness: Brightness.dark, useMaterial3: true),
    home: const StudioPage(),
  );
}
