import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';

import 'l10n.dart';
import 'theme.dart';
import 'ui.dart';

/// Where the print shop's profile is kept once chosen, and loading it.
class PrintProfiles {
  const PrintProfiles(this.file);

  /// The chosen profile; missing when the built-in one is used.
  final File file;

  /// The chosen printer, or the built-in one when none is chosen or the
  /// chosen one can't be read any more.
  Future<MPaintPrinter> load() async {
    if (file.existsSync()) {
      try {
        return await MPaintPrinter.load(await file.readAsBytes());
      } on MPaintException {
        // Fall back to the built-in profile below.
      }
    }
    return MPaintPrinter.load();
  }

  /// Checks [bytes] is a printer profile, then keeps it. Throws
  /// [MPaintException] with the reason when it isn't one.
  Future<MPaintPrinter> use(Uint8List bytes) async {
    final p = await MPaintPrinter.load(bytes);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes, flush: true);
    return p;
  }

  Future<void> reset() async {
    if (file.existsSync()) await file.delete();
  }
}

/// A grey copy of [rgba] with bright stripes where [outside] is set.
Uint8List markOutside(Uint8List rgba, Uint8List outside, int width) {
  final out = Uint8List(rgba.length);
  for (var i = 0; i < outside.length; i++) {
    final x = i % width, y = i ~/ width, p = i * 4;
    final grey = (0.3 * rgba[p] + 0.59 * rgba[p + 1] + 0.11 * rgba[p + 2]).round();
    final stripe = outside[i] != 0 && ((x + y) ~/ 4).isEven;
    out[p] = stripe ? 255 : grey;
    out[p + 1] = stripe ? 0 : grey;
    out[p + 2] = stripe ? 200 : grey;
    out[p + 3] = rgba[p + 3];
  }
  return out;
}

enum _Show { screen, print, changed }

/// Shows the drawing as it is, as it will print with the chosen printer
/// profile, and which colours print can't show; saves a CMYK file for
/// print shops.
class PrintPreviewPage extends StatefulWidget {
  const PrintPreviewPage({
    super.key,
    required this.rgba,
    required this.width,
    required this.height,
    required this.profiles,
    this.color,
    this.onSave,
  });
  final Uint8List rgba;
  final int width, height;
  final PrintProfiles profiles;

  /// The brush colour, to show its inks.
  final Color? color;

  /// Saves or shares a finished CMYK TIFF.
  final Future<void> Function(Uint8List tiff)? onSave;

  @override
  State<PrintPreviewPage> createState() => _PrintPreviewPageState();
}

class _PrintPreviewPageState extends State<PrintPreviewPage> {
  MPaintPrinter? _printer;
  double? _share;
  final _images = <_Show, ui.Image>{};
  _Show _show = _Show.print;
  String? _problem;
  bool _saving = false, _more = false;
  int _dpi = 300;
  late final int _w, _h;
  late final Uint8List _small;

  @override
  void initState() {
    super.initState();
    final scale = math.min(1.0, 1200 / math.max(widget.width, widget.height));
    _w = math.max(1, (widget.width * scale).round());
    _h = math.max(1, (widget.height * scale).round());
    _small = estimateScreen(widget.rgba, widget.width, widget.height, _w, _h);
    unawaited(_start());
  }

  Future<void> _start() async {
    final p = await widget.profiles.load();
    if (!mounted) {
      p.dispose();
      return;
    }
    await _use(p);
  }

  Future<void> _use(MPaintPrinter p) async {
    final old = _printer;
    setState(() {
      _printer = p;
      _share = null;
    });
    old?.dispose();
    final look = await p.proof(_small);
    Future<ui.Image> image(Uint8List px) async {
      final buf = await ui.ImmutableBuffer.fromUint8List(px);
      final d = ui.ImageDescriptor.raw(buf, width: _w, height: _h, pixelFormat: ui.PixelFormat.rgba8888);
      final frame = await (await d.instantiateCodec()).getNextFrame();
      return frame.image;
    }

    final imgs = {
      _Show.screen: await image(_small),
      _Show.print: await image(look.rgba),
      _Show.changed: await image(markOutside(_small, look.outside, _w)),
    };
    if (!mounted || _printer != p) {
      for (final i in imgs.values) {
        i.dispose();
      }
      return;
    }
    setState(() {
      for (final i in _images.values) {
        i.dispose();
      }
      _images
        ..clear()
        ..addAll(imgs);
      _share = look.outsideShare;
    });
  }

  Future<void> _pickProfile() async {
    final file = await openFile(
      acceptedTypeGroups: [
        const XTypeGroup(label: 'Colour profiles', extensions: ['icc', 'icm']),
      ],
    );
    if (file == null) return;
    try {
      final p = await widget.profiles.use(await file.readAsBytes());
      if (!mounted) {
        p.dispose();
        return;
      }
      setState(() => _problem = null);
      await _use(p);
    } on MPaintException catch (e) {
      if (mounted) setState(() => _problem = '${tr('That profile can\'t be used')}: ${e.message}');
    }
  }

  Future<void> _builtIn() async {
    await widget.profiles.reset();
    final p = await MPaintPrinter.load();
    if (!mounted) {
      p.dispose();
      return;
    }
    setState(() => _problem = null);
    await _use(p);
  }

  Future<void> _save() async {
    final p = _printer, onSave = widget.onSave;
    if (p == null || onSave == null) return;
    setState(() => _saving = true);
    try {
      await onSave(await p.cmykTiff(widget.rgba, widget.width, widget.height, dpi: _dpi));
    } on MPaintException catch (e) {
      if (mounted) setState(() => _problem = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    for (final i in _images.values) {
      i.dispose();
    }
    _printer?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final p = _printer, share = _share, img = _images[_show];
    final color = widget.color;
    final ink = p != null && color != null ? p.inkOf(color.toARGB32()) : null;
    return Scaffold(
      backgroundColor: c.desk,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  ToolButton(icon: 'back', label: tr('Back'), onPressed: () => Navigator.pop(context)),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      tr('Print preview'),
                      style: TextStyle(fontFamily: titleFont, fontSize: 24, fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (widget.onSave != null)
                    StudioButton(
                      _saving ? tr('Saving…') : tr('Save for print'),
                      icon: 'print',
                      onPressed: p == null || _saving ? null : () => unawaited(_save()),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Segmented<_Show>(
                items: const [(_Show.screen, 'Screen'), (_Show.print, 'Printed'), (_Show.changed, 'What changes')],
                value: _show,
                onChanged: (v) => setState(() => _show = v),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: img == null
                    ? Center(
                        child: Text(tr('Working out the print colours…'), style: TextStyle(color: c.text2)),
                      )
                    : Container(
                        color: const Color(0xFFFFFFFF),
                        child: RawImage(image: img, fit: BoxFit.contain),
                      ),
              ),
              const SizedBox(height: 10),
              if (share != null)
                Text(
                  share < 0.005
                      ? tr('Nearly every colour should print close to how it looks here.')
                      : '${(share * 100).toStringAsFixed(share < 0.1 ? 1 : 0)}% '
                            '${tr('of the drawing is brighter than print can show, and will print duller.')}',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
              if (ink != null && color != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    spacing: 8,
                    children: [
                      Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          color: color.withAlpha(255),
                          shape: BoxShape.circle,
                          border: Border.all(color: c.line),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          '${tr('Brush colour in ink')}: $ink'
                          '${ink.outside ? ' · ${tr('prints duller')}' : ''}',
                          key: const Key('brush ink'),
                          style: TextStyle(fontSize: 13, color: c.text2),
                        ),
                      ),
                    ],
                  ),
                ),
              if (_problem case final problem?)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(problem, style: const TextStyle(fontSize: 13, color: Color(0xFFB3261E))),
                ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      p == null
                          ? ''
                          : p.builtIn
                          ? tr(
                              'Printer: a typical press on coated paper. For exact colours, use your print shop\'s profile.',
                            )
                          : '${tr('Printer')}: ${p.name}',
                      style: TextStyle(fontSize: 12, color: c.text2),
                    ),
                  ),
                  TextButton(onPressed: () => setState(() => _more = !_more), child: Text(tr(_more ? 'Less' : 'More'))),
                ],
              ),
              if (_more)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StudioButton(
                      'Use a print shop\'s profile…',
                      kind: StudioButtonKind.soft,
                      onPressed: () => unawaited(_pickProfile()),
                    ),
                    if (p != null && !p.builtIn)
                      StudioButton(
                        'Use the built-in profile',
                        kind: StudioButtonKind.soft,
                        onPressed: () => unawaited(_builtIn()),
                      ),
                    if (widget.onSave != null) ...[
                      Text(tr('Dots per inch'), style: TextStyle(fontSize: 13, color: c.text2)),
                      SizedBox(
                        width: 220,
                        child: Segmented<int>(
                          items: const [(150, '150'), (300, '300'), (600, '600')],
                          value: _dpi,
                          onChanged: (v) => setState(() => _dpi = v),
                        ),
                      ),
                    ],
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// [rgba] shrunk to [w] by [h] by picking pixels.
Uint8List estimateScreen(Uint8List rgba, int width, int height, int w, int h) {
  final out = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    final sy = math.min(height - 1, y * height ~/ h);
    for (var x = 0; x < w; x++) {
      final sx = math.min(width - 1, x * width ~/ w);
      out.setRange((y * w + x) * 4, (y * w + x) * 4 + 4, rgba, (sy * width + sx) * 4);
    }
  }
  return out;
}
