import 'dart:io';
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n.dart';
import 'theme.dart';
import 'ui.dart';

/// A font the text tool offers.
class TextFont {
  const TextFont(this.family, this.label, {this.hindi = false, this.bold = true});
  final String family, label;

  /// Has Hindi (Devanagari) letters of its own.
  final bool hindi;

  /// Has a bold weight.
  final bool bold;
}

/// Fonts shipped with the app, all under the SIL Open Font License.
const builtInFonts = [
  TextFont('Inter', 'Inter'),
  TextFont('Noto Serif', 'Noto Serif'),
  TextFont('Space Grotesk', 'Space Grotesk', bold: false),
  TextFont('Caveat', 'Caveat', bold: false),
  TextFont('JetBrains Mono', 'JetBrains Mono', bold: false),
  TextFont('Noto Sans Devanagari', 'Noto Sans Devanagari', hindi: true),
  TextFont('Baloo 2', 'Baloo 2', hindi: true, bold: false),
];

/// What the text tool puts on the drawing.
class TextSpec {
  const TextSpec({
    required this.text,
    required this.font,
    required this.size,
    required this.color,
    this.bold = false,
    this.align = TextAlign.left,
  });
  final String text;
  final String font;

  /// Letter height in canvas pixels.
  final double size;
  final Color color;
  final bool bold;
  final TextAlign align;

  TextStyle get style => TextStyle(
    fontFamily: font,
    fontFamilyFallback: devanagariFallback,
    fontSize: size,
    height: 1.2,
    color: color,
    fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
  );
}

/// Text drawn into pixels: straight RGBA8 bytes, width and height.
typedef RenderedText = ({Uint8List rgba, int width, int height});

/// Draws [spec] into straight RGBA8, wrapping lines at [maxWidth] canvas
/// pixels. Null when there is nothing to draw.
Future<RenderedText?> renderText(TextSpec spec, {required double maxWidth}) async {
  if (spec.text.trim().isEmpty) return null;
  final painter = TextPainter(
    text: TextSpan(text: spec.text, style: spec.style),
    textAlign: spec.align,
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: maxWidth.clamp(16, 16384));
  // A little room for letters that lean past their box.
  final pad = (spec.size * 0.15).ceil();
  final w = (painter.width.ceil() + pad * 2).clamp(1, 16384);
  final h = (painter.height.ceil() + pad * 2).clamp(1, 16384);
  final recorder = ui.PictureRecorder();
  painter.paint(Canvas(recorder), Offset(pad.toDouble(), pad.toDouble()));
  final picture = recorder.endRecording();
  final image = await picture.toImage(w, h);
  picture.dispose();
  painter.dispose();
  final data = await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
  image.dispose();
  if (data == null) return null;
  return (rgba: data.buffer.asUint8List(), width: w, height: h);
}

/// A picture file turned into straight RGBA8, shrunk to fit within
/// [maxWidth] by [maxHeight] if it is bigger. Null if it can't be read.
Future<RenderedText?> decodePicture(Uint8List bytes, {required int maxWidth, required int maxHeight}) async {
  try {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    final (w0, h0) = (descriptor.width, descriptor.height);
    final scale = [1.0, maxWidth / w0, maxHeight / h0].reduce((a, b) => a < b ? a : b);
    final codec = await descriptor.instantiateCodec(
      targetWidth: (w0 * scale).round().clamp(1, maxWidth),
      targetHeight: (h0 * scale).round().clamp(1, maxHeight),
    );
    final frame = await codec.getNextFrame();
    final image = frame.image;
    final data = await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
    final out = data == null ? null : (rgba: data.buffer.asUint8List(), width: image.width, height: image.height);
    image.dispose();
    codec.dispose();
    descriptor.dispose();
    buffer.dispose();
    return out;
  } catch (_) {
    return null;
  }
}

/// Fonts the person added, kept in the app's own folder.
class UserFonts {
  UserFonts(this.dir);
  final Directory dir;
  final List<TextFont> fonts = [];

  static String _family(String file) => 'User ${file.replaceAll(RegExp(r'\.(ttf|otf)$', caseSensitive: false), '')}';

  /// Loads every font file in the folder.
  Future<void> load() async {
    if (!await dir.exists()) return;
    await for (final f in dir.list()) {
      if (f is File && RegExp(r'\.(ttf|otf)$', caseSensitive: false).hasMatch(f.path)) {
        await _register(f.uri.pathSegments.last, await f.readAsBytes());
      }
    }
  }

  Future<TextFont?> _register(String name, Uint8List bytes) async {
    final family = _family(name);
    if (fonts.any((f) => f.family == family)) return fonts.firstWhere((f) => f.family == family);
    try {
      final loader = FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
    } catch (_) {
      return null;
    }
    final font = TextFont(family, family.substring(5), bold: false);
    fonts.add(font);
    return font;
  }

  /// Asks for a font file, copies it in and loads it. Null if none was
  /// picked or it isn't a font.
  Future<TextFont?> pick() async {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'Fonts',
          extensions: ['ttf', 'otf'],
          uniformTypeIdentifiers: ['public.truetype-ttf-font', 'public.opentype-font'],
        ),
      ],
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    final name = file.name.replaceAll(RegExp(r'[^\w .-]'), '_');
    final font = await _register(name, bytes);
    if (font == null) return null;
    await dir.create(recursive: true);
    await File('${dir.path}/$name').writeAsBytes(bytes);
    return font;
  }
}

/// Writes text, picks its font, size and style, and shows how it looks.
class TextSheet extends StatefulWidget {
  const TextSheet({super.key, required this.color, required this.onAdd, this.userFonts, this.onClose});
  final Color color;
  final ValueChanged<TextSpec> onAdd;
  final UserFonts? userFonts;
  final VoidCallback? onClose;

  @override
  State<TextSheet> createState() => _TextSheetState();
}

class _TextSheetState extends State<TextSheet> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  String _font = 'Inter';
  double _size = 96;
  bool _bold = false;
  TextAlign _align = TextAlign.left;

  @override
  void initState() {
    super.initState();
    // Autofocus alone loses to the drawing screen's keyboard focus.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  List<TextFont> get _fonts => [...builtInFonts, ...?widget.userFonts?.fonts];

  TextSpec get _spec => TextSpec(
    text: _text.text,
    font: _font,
    size: _size,
    color: widget.color,
    bold: _bold && (_fonts.where((f) => f.family == _font).firstOrNull?.bold ?? false),
    align: _align,
  );

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final spec = _spec;
    final fontInfo = _fonts.where((f) => f.family == _font).firstOrNull;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(tr('Add text'), onClose: widget.onClose),
        TextField(
          controller: _text,
          focusNode: _focus,
          minLines: 1,
          maxLines: 4,
          textAlign: _align,
          decoration: InputDecoration(
            hintText: tr('Type here, in English or Hindi'),
            border: const OutlineInputBorder(),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        Container(
          height: 72,
          alignment: switch (_align) {
            TextAlign.center => Alignment.center,
            TextAlign.right => Alignment.centerRight,
            _ => Alignment.centerLeft,
          },
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: c.raise, borderRadius: BorderRadius.circular(12)),
          child: Text(
            _text.text.isEmpty ? tr('Your text') : _text.text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: _align,
            style: spec.style.copyWith(fontSize: 28, color: _text.text.isEmpty ? c.text2 : widget.color),
          ),
        ),
        const SectionLabel('Font'),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final f in _fonts)
              ChoiceChip(
                label: Text(
                  f.hindi ? '${f.label} · हिंदी' : f.label,
                  style: TextStyle(fontFamily: f.family, fontFamilyFallback: devanagariFallback),
                ),
                selected: _font == f.family,
                onSelected: (_) => setState(() => _font = f.family),
              ),
            if (widget.userFonts != null)
              ActionChip(
                avatar: const Icon(Icons.add, size: 18),
                label: Text(tr('Add a font file')),
                onPressed: () async {
                  final f = await widget.userFonts!.pick();
                  if (f != null && mounted) setState(() => _font = f.family);
                },
              ),
          ],
        ),
        const SizedBox(height: 8),
        LabeledSlider(
          label: tr('Size'),
          value: _size,
          min: 12,
          max: 480,
          text: '${_size.round()} px',
          onChanged: (v) => setState(() => _size = v.roundToDouble()),
        ),
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: Segmented<TextAlign>(
                items: const [(TextAlign.left, 'Left'), (TextAlign.center, 'Centre'), (TextAlign.right, 'Right')],
                value: _align,
                onChanged: (v) => setState(() => _align = v),
              ),
            ),
            if (fontInfo?.bold ?? false)
              FilterChip(
                label: Text(tr('Bold'), style: const TextStyle(fontWeight: FontWeight.w700)),
                selected: _bold,
                onSelected: (v) => setState(() => _bold = v),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          tr('The text goes on a new layer in the colour in use. Drag it into place after.'),
          style: TextStyle(fontSize: 12, color: c.text2),
        ),
        const SizedBox(height: 12),
        StudioButton('Add to the drawing', onPressed: _text.text.trim().isEmpty ? null : () => widget.onAdd(spec)),
      ],
    );
  }
}
