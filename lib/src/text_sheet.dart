import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart' show ViewTransform;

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

/// Fonts made for one script, under More. Any font already shows these
/// scripts through the fallback fonts; these set the whole text in one.
const scriptFonts = [
  TextFont('Noto Sans Bengali', 'বাংলা · অসমীয়া'),
  TextFont('Noto Sans Gurmukhi', 'ਪੰਜਾਬੀ'),
  TextFont('Noto Sans Gujarati', 'ગુજરાતી'),
  TextFont('Noto Sans Oriya', 'ଓଡ଼ିଆ'),
  TextFont('Noto Sans Tamil', 'தமிழ்'),
  TextFont('Noto Sans Telugu', 'తెలుగు'),
  TextFont('Noto Sans Kannada', 'ಕನ್ನಡ'),
  TextFont('Noto Sans Malayalam', 'മലയാളം'),
  TextFont('Noto Sans Sinhala', 'සිංහල'),
  TextFont('Noto Nastaliq Urdu', 'اردو نستعلیق'),
  TextFont('Noto Naskh Arabic', 'العربية نسخ'),
  TextFont('Noto Sans Arabic', 'العربية'),
  TextFont('Noto Sans Hebrew', 'עברית'),
  TextFont('Noto Sans Thai', 'ไทย'),
  TextFont('Noto Sans Lao', 'ລາວ'),
  TextFont('Noto Sans Khmer', 'ខ្មែរ'),
  TextFont('Noto Sans Myanmar', 'မြန်မာ'),
  TextFont('Noto Sans Georgian', 'ქართული'),
  TextFont('Noto Sans Armenian', 'Հայերեն'),
  TextFont('Noto Sans Ethiopic', 'አማርኛ'),
];

/// A comic balloon drawn around the text.
enum Balloon {
  none('No balloon'),
  speech('Speech'),
  thought('Thought'),
  shout('Shout'),
  caption('Caption box');

  const Balloon(this.label);
  final String label;
}

/// What the text tool puts on the drawing.
class TextSpec {
  const TextSpec({
    required this.text,
    required this.font,
    required this.size,
    required this.color,
    this.bold = false,
    this.align = TextAlign.left,
    this.balloon = Balloon.none,
    this.tailRight = false,
  });
  final String text;
  final String font;

  /// Letter height in canvas pixels.
  final double size;
  final Color color;
  final bool bold;
  final TextAlign align;

  /// A balloon around the text, white with an outline in the text colour.
  final Balloon balloon;

  /// The balloon's tail points down to the right (else down to the left).
  final bool tailRight;

  /// Arabic, Hebrew and Urdu text runs right to left.
  TextDirection get direction => readsRightToLeft(text) ? TextDirection.rtl : TextDirection.ltr;

  Map<String, Object?> toJson() => {
    'text': text,
    'font': font,
    'size': size,
    'color': color.toARGB32(),
    if (bold) 'bold': true,
    'align': align.name,
    if (balloon != Balloon.none) 'balloon': balloon.name,
    if (tailRight) 'tailRight': true,
  };

  static TextSpec? fromJson(Object? j) {
    if (j is! Map || j['text'] is! String) return null;
    return TextSpec(
      text: j['text'] as String,
      font: j['font'] is String ? j['font'] as String : 'Inter',
      size: (j['size'] is num ? (j['size'] as num).toDouble() : 96.0).clamp(4.0, 2000.0),
      color: Color(j['color'] is int ? j['color'] as int : 0xFF000000),
      bold: j['bold'] == true,
      align: TextAlign.values.where((a) => a.name == j['align']).firstOrNull ?? TextAlign.left,
      balloon: Balloon.values.where((b) => b.name == j['balloon']).firstOrNull ?? Balloon.none,
      tailRight: j['tailRight'] == true,
    );
  }

  TextStyle get style => TextStyle(
    fontFamily: font,
    fontFamilyFallback: scriptFallback,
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
  final p = _textPicture(spec, maxWidth: maxWidth);
  if (p == null) return null;
  return _toPixels(p.picture, p.width, p.height);
}

/// Draws [spec] as it sits on the drawing after being moved: [place] maps
/// the text's own pixels onto canvas pixels. Gives the pixels and where
/// their top-left corner goes. Drawn fresh, so it stays sharp however it
/// was scaled or turned.
Future<({RenderedText px, Offset at})?> renderTextPlaced(
  TextSpec spec, {
  required double maxWidth,
  required ViewTransform place,
}) async {
  final p = _textPicture(spec, maxWidth: maxWidth);
  if (p == null) return null;
  final corners = [
    for (final c in [Offset.zero, Offset(p.width.toDouble(), 0), Offset(0, p.height.toDouble())]) place.apply(c),
    place.apply(Offset(p.width.toDouble(), p.height.toDouble())),
  ];
  final l = corners.map((c) => c.dx).reduce(math.min).floorToDouble();
  final t = corners.map((c) => c.dy).reduce(math.min).floorToDouble();
  final r = corners.map((c) => c.dx).reduce(math.max).ceilToDouble();
  final b = corners.map((c) => c.dy).reduce(math.max).ceilToDouble();
  final w = (r - l).clamp(1, 16384).toInt(), h = (b - t).clamp(1, 16384).toInt();
  final recorder = ui.PictureRecorder();
  Canvas(recorder)
    ..translate(-l, -t)
    ..transform(
      Float64List.fromList([
        place.a, place.b, 0, 0, //
        place.c, place.d, 0, 0,
        0, 0, 1, 0,
        place.tx, place.ty, 0, 1,
      ]),
    )
    ..drawPicture(p.picture);
  p.picture.dispose();
  final px = await _toPixels(recorder.endRecording(), w, h);
  return px == null ? null : (px: px, at: Offset(l, t));
}

Future<RenderedText?> _toPixels(ui.Picture picture, int w, int h) async {
  final image = await picture.toImage(w, h);
  picture.dispose();
  final data = await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
  image.dispose();
  if (data == null) return null;
  return (rgba: data.buffer.asUint8List(), width: w, height: h);
}

({ui.Picture picture, int width, int height})? _textPicture(TextSpec spec, {required double maxWidth}) {
  if (spec.text.trim().isEmpty) return null;
  final b = spec.balloon;
  final painter = TextPainter(
    text: TextSpan(text: spec.text, style: spec.style),
    textAlign: b == Balloon.none ? spec.align : TextAlign.center,
    textDirection: spec.direction,
  )..layout(maxWidth: (b == Balloon.none ? maxWidth : maxWidth * 0.6).clamp(16, 16384));
  // A little room for letters that lean past their box.
  final pad = (spec.size * 0.15).ceil();
  final text = Size(painter.width + pad * 2, painter.height + pad * 2);
  final shape = b == Balloon.none ? null : balloonPath(b, text, spec.size, tailRight: spec.tailRight);
  final bounds = shape == null ? Offset.zero & text : shape.path.getBounds().inflate(shape.line);
  final w = bounds.width.ceil().clamp(1, 16384);
  final h = bounds.height.ceil().clamp(1, 16384);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..translate(-bounds.left, -bounds.top);
  if (shape != null) {
    canvas.drawPath(shape.path, Paint()..color = const Color(0xFFFFFFFF));
    canvas.drawPath(
      shape.path,
      Paint()
        ..color = spec.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = shape.line
        ..strokeJoin = StrokeJoin.round,
    );
  }
  painter.paint(canvas, Offset(pad.toDouble(), pad.toDouble()));
  painter.dispose();
  return (picture: recorder.endRecording(), width: w, height: h);
}

/// The outline of a balloon around text that fills (0, 0) to [text], and
/// the width of its line. Letters are [size] pixels tall.
({Path path, double line}) balloonPath(Balloon b, Size text, double size, {bool tailRight = false}) {
  final line = (size * 0.07).clamp(2.0, 24.0);
  final centre = text.center(Offset.zero);
  // An ellipse through the text box's corners, with some room.
  final rx = text.width / 2 * 1.42 + size * 0.35, ry = text.height / 2 * 1.42 + size * 0.35;
  final oval = Rect.fromCenter(center: centre, width: rx * 2, height: ry * 2);
  final dir = tailRight ? 1.0 : -1.0;
  // Where the tail leaves the balloon and where its point is.
  final tailBase = centre + Offset(dir * rx * 0.35, ry * 0.92);
  final tailTip = centre + Offset(dir * rx * 0.85, ry + size * 1.3);
  final halfBase = (rx * 0.12).clamp(size * 0.2, size * 0.8);
  switch (b) {
    case Balloon.none:
      return (path: Path()..addRect(Offset.zero & text), line: line);
    case Balloon.caption:
      final box = (Offset.zero & text).inflate(size * 0.35);
      return (path: Path()..addRect(box), line: line);
    case Balloon.speech:
      final tail = Path()
        ..moveTo(tailBase.dx - halfBase, tailBase.dy - halfBase * 0.5)
        ..lineTo(tailTip.dx, tailTip.dy)
        ..lineTo(tailBase.dx + halfBase, tailBase.dy - halfBase * 0.5)
        ..close();
      return (path: Path.combine(PathOperation.union, Path()..addOval(oval), tail), line: line);
    case Balloon.thought:
      // Bumps round the ellipse, then smaller and smaller puffs to the tip.
      var cloud = Path()..addOval(oval.deflate(size * 0.15));
      const bumps = 14;
      for (var i = 0; i < bumps; i++) {
        final a = i / bumps * 2 * math.pi;
        final p = centre + Offset(math.cos(a) * rx, math.sin(a) * ry);
        final r = (rx + ry) / 2 * 0.28;
        cloud = Path.combine(PathOperation.union, cloud, Path()..addOval(Rect.fromCircle(center: p, radius: r)));
      }
      final puffs = Path();
      for (var i = 0; i < 3; i++) {
        final t = (i + 1) / 3.5;
        final p = Offset.lerp(centre + Offset(dir * rx * 0.5, ry * 1.15), tailTip, t)!;
        puffs.addOval(Rect.fromCircle(center: p, radius: math.max(size * 0.5, ry * 0.22) * (1 - i * 0.28)));
      }
      return (path: Path.combine(PathOperation.union, cloud, puffs), line: line);
    case Balloon.shout:
      // A burst: points out from the ellipse, long and short in turn.
      const points = 22;
      final burst = Path();
      for (var i = 0; i < points * 2; i++) {
        final a = i / (points * 2) * 2 * math.pi;
        final k = i.isEven ? 1.28 + (i % 4 == 0 ? 0.08 : 0) : 1.0;
        final p = centre + Offset(math.cos(a) * rx * k, math.sin(a) * ry * k);
        i == 0 ? burst.moveTo(p.dx, p.dy) : burst.lineTo(p.dx, p.dy);
      }
      burst.close();
      final tail = Path()
        ..moveTo(tailBase.dx - halfBase, tailBase.dy)
        ..lineTo(tailTip.dx + dir * size * 0.4, tailTip.dy + size * 0.3)
        ..lineTo(tailBase.dx + halfBase, tailBase.dy)
        ..close();
      return (path: Path.combine(PathOperation.union, burst, tail), line: line * 1.3);
  }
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
  const TextSheet({
    super.key,
    required this.color,
    required this.onAdd,
    this.userFonts,
    this.onClose,
    this.editing,
    this.onUpdate,
  });
  final Color color;
  final ValueChanged<TextSpec> onAdd;

  /// The text on the layer in use, to change it. Null for new text.
  final TextSpec? editing;

  /// Changes the text on the layer in use.
  final ValueChanged<TextSpec>? onUpdate;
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
  Balloon _balloon = Balloon.none;
  bool _tailRight = false;
  bool _more = false;
  Color? _color;

  @override
  void initState() {
    super.initState();
    if (widget.editing case final e?) {
      _text.text = e.text;
      _font = e.font;
      _size = e.size;
      _bold = e.bold;
      _align = e.align;
      _balloon = e.balloon;
      _tailRight = e.tailRight;
      _color = e.color;
      _more = scriptFonts.any((f) => f.family == e.font);
    }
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

  List<TextFont> get _fonts => [...builtInFonts, ...scriptFonts, ...?widget.userFonts?.fonts];

  TextSpec get _spec => TextSpec(
    text: _text.text,
    font: _font,
    size: _size,
    color: _color ?? widget.color,
    bold: _bold && (_fonts.where((f) => f.family == _font).firstOrNull?.bold ?? false),
    align: _align,
    balloon: _balloon,
    tailRight: _tailRight,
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
        SheetHead(tr(widget.editing == null ? 'Add text' : 'Change the text'), onClose: widget.onClose),
        TextField(
          controller: _text,
          focusNode: _focus,
          minLines: 1,
          maxLines: 4,
          textAlign: _align,
          textDirection: spec.direction,
          decoration: InputDecoration(hintText: tr('Type here, in any language'), border: const OutlineInputBorder()),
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
            textDirection: spec.direction,
            style: spec.style.copyWith(fontSize: 28, color: _text.text.isEmpty ? c.text2 : spec.color),
          ),
        ),
        const SectionLabel('Font'),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final f in [...builtInFonts, ...?widget.userFonts?.fonts, if (_more) ...scriptFonts])
              ChoiceChip(
                label: Text(
                  f.hindi ? '${f.label} · हिंदी' : f.label,
                  style: TextStyle(fontFamily: f.family, fontFamilyFallback: scriptFallback),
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
            ActionChip(
              avatar: Icon(_more ? Icons.expand_less : Icons.translate, size: 18),
              label: Text(tr(_more ? 'Fewer fonts' : 'Fonts for other scripts')),
              onPressed: () => setState(() => _more = !_more),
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
        const SectionLabel('Comic balloon'),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final b in Balloon.values)
              ChoiceChip(
                label: Text(tr(b.label)),
                selected: _balloon == b,
                onSelected: (_) => setState(() => _balloon = b),
              ),
          ],
        ),
        if (_balloon != Balloon.none && _balloon != Balloon.caption) ...[
          const SizedBox(height: 8),
          Segmented<bool>(
            items: const [(false, 'Tail to the left'), (true, 'Tail to the right')],
            value: _tailRight,
            onChanged: (v) => setState(() => _tailRight = v),
          ),
        ],
        const SizedBox(height: 8),
        Text(
          tr(
            widget.editing == null
                ? 'The text goes on a new layer in the colour in use. Drag it into place after. It stays editable: pick its layer and open Text again.'
                : 'The text is drawn again where it is. Anything else painted on its layer goes, so paint on another layer.',
          ),
          style: TextStyle(fontSize: 12, color: c.text2),
        ),
        const SizedBox(height: 12),
        if (widget.editing != null && widget.onUpdate != null) ...[
          if (_color != widget.color)
            TextButton(
              onPressed: () => setState(() => _color = widget.color),
              child: Text(tr('Use the colour in use now')),
            ),
          StudioButton('Change the text', onPressed: _text.text.trim().isEmpty ? null : () => widget.onUpdate!(spec)),
          const SizedBox(height: 6),
          TextButton(
            onPressed: _text.text.trim().isEmpty ? null : () => widget.onAdd(spec),
            child: Text(tr('Add as new text instead')),
          ),
        ] else
          StudioButton('Add to the drawing', onPressed: _text.text.trim().isEmpty ? null : () => widget.onAdd(spec)),
      ],
    );
  }
}
