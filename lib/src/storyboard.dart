import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'l10n.dart';
import 'theme.dart';
import 'ui.dart';

/// One storyboard panel's notes: what happens in the shot and how long it
/// stays on screen.
class ShotNote {
  const ShotNote({this.note = '', this.seconds = defaultSeconds});
  static const defaultSeconds = 2.0;
  final String note;
  final double seconds;

  ShotNote copyWith({String? note, double? seconds}) =>
      ShotNote(note: note ?? this.note, seconds: seconds ?? this.seconds);
}

/// The notes of every panel, by layer id, as kept with the drawing.
class StoryNotes {
  StoryNotes([Map<int, ShotNote>? shots]) : shots = {...?shots};
  final Map<int, ShotNote> shots;

  ShotNote operator [](int layer) => shots[layer] ?? const ShotNote();

  static StoryNotes parse(Object? v) {
    final out = StoryNotes();
    if (v is! Map) return out;
    for (final MapEntry(:key, :value) in v.entries) {
      final id = int.tryParse('$key');
      if (id == null || value is! Map) continue;
      final note = value['note'], sec = value['sec'];
      out.shots[id] = ShotNote(
        note: note is String ? note : '',
        seconds: sec is num ? sec.toDouble().clamp(0.25, 60.0) : ShotNote.defaultSeconds,
      );
    }
    return out;
  }

  /// Null when nothing has been written, so untouched drawings keep no
  /// storyboard notes.
  Object? toJson() {
    final kept = {
      for (final MapEntry(:key, :value) in shots.entries)
        if (value.note.isNotEmpty || value.seconds != ShotNote.defaultSeconds)
          '$key': {'note': value.note, 'sec': value.seconds},
    };
    return kept.isEmpty ? null : kept;
  }

  /// How long all of [panels] run, in seconds.
  double total(List<int> panels) => panels.fold(0.0, (t, id) => t + this[id].seconds);
}

/// The frames rate of an animatic: each panel is held for a whole number
/// of these frames.
const animaticFps = 4;

/// The pictures of an animatic, in order: each panel's picture repeated for
/// as long as it stays on screen, at [animaticFps].
List<T> animaticFrames<T>(List<T> pictures, List<double> seconds) => [
  for (final (i, p) in pictures.indexed)
    for (var k = 0; k < math.max(1, (seconds[i] * animaticFps).round()); k++) p,
];

/// "1:05" style time.
String clock(double seconds) {
  final s = seconds.round();
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// The storyboard: every panel (a frame of the animation) with its shot
/// note and how long it lasts, a button to add a panel, and the ways to
/// share it.
class StoryboardSheet extends StatelessWidget {
  const StoryboardSheet({
    super.key,
    required this.panels,
    required this.notes,
    required this.current,
    required this.onPick,
    required this.onNote,
    required this.onAdd,
    required this.onVideo,
    required this.onBoard,
    this.thumbs = const {},
    this.hasSound = false,
    this.onSound,
    this.onClose,
  });

  /// The panels' layer ids and names, in order.
  final List<(int, String)> panels;
  final StoryNotes notes;
  final int? current;
  final Map<int, File> thumbs;
  final bool hasSound;
  final ValueChanged<int> onPick;
  final void Function(int layer, ShotNote note) onNote;
  final VoidCallback onAdd, onVideo, onBoard;
  final VoidCallback? onSound, onClose;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final total = notes.total([for (final (id, _) in panels) id]);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(tr('Storyboard'), onClose: onClose),
        Text(
          panels.length == 1 ? tr('1 panel · ${clock(total)}') : tr('${panels.length} panels · ${clock(total)}'),
          style: TextStyle(fontSize: 13, color: c.text2),
        ),
        const SizedBox(height: 6),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 360),
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final (i, (id, name)) in panels.indexed)
                _PanelRow(
                  key: ValueKey('panel $id'),
                  number: i + 1,
                  name: name,
                  note: notes[id],
                  thumb: thumbs[id],
                  selected: id == current,
                  onTap: () => onPick(id),
                  onChanged: (n) => onNote(id, n),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              key: const Key('add panel'),
              onPressed: onAdd,
              icon: const Icon(Icons.add, size: 18),
              label: Text(tr('Add a panel')),
            ),
            if (onSound != null)
              OutlinedButton.icon(
                onPressed: onSound,
                icon: const Icon(Icons.music_note, size: 18),
                label: Text(tr(hasSound ? 'Change the sound' : 'Add sound')),
              ),
            FilledButton.icon(
              key: const Key('animatic'),
              onPressed: panels.isEmpty ? null : onVideo,
              icon: const Icon(Icons.movie, size: 18),
              label: Text(tr('Share as a video')),
            ),
            OutlinedButton.icon(
              key: const Key('board'),
              onPressed: panels.isEmpty ? null : onBoard,
              icon: const Icon(Icons.grid_view, size: 18),
              label: Text(tr('Share the board')),
            ),
          ],
        ),
      ],
    );
  }
}

class _PanelRow extends StatefulWidget {
  const _PanelRow({
    super.key,
    required this.number,
    required this.name,
    required this.note,
    required this.selected,
    required this.onTap,
    required this.onChanged,
    this.thumb,
  });
  final int number;
  final String name;
  final ShotNote note;
  final File? thumb;
  final bool selected;
  final VoidCallback onTap;
  final ValueChanged<ShotNote> onChanged;

  @override
  State<_PanelRow> createState() => _PanelRowState();
}

class _PanelRowState extends State<_PanelRow> {
  late final _text = TextEditingController(text: widget.note.note);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final sec = widget.note.seconds;
    void seconds(double v) => widget.onChanged(ShotNote(note: _text.text, seconds: (v * 4).round() / 4));
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: widget.selected ? c.accent : c.line, width: widget.selected ? 2 : 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          InkWell(
            onTap: widget.onTap,
            child: SizedBox(
              width: 72,
              height: 54,
              child: DecoratedBox(
                decoration: BoxDecoration(color: c.raise, borderRadius: BorderRadius.circular(6)),
                child: widget.thumb == null
                    ? Center(
                        child: Text('${widget.number}', style: TextStyle(fontSize: 18, color: c.text2)),
                      )
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: Image.file(widget.thumb!, fit: BoxFit.contain, gaplessPlayback: true),
                      ),
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(tr('Shot ${widget.number}'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                TextField(
                  key: Key('shot note ${widget.number}'),
                  controller: _text,
                  minLines: 1,
                  maxLines: 3,
                  style: const TextStyle(fontSize: 13),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: tr('What happens, the camera, the dialogue'),
                    border: InputBorder.none,
                  ),
                  onChanged: (t) => widget.onChanged(widget.note.copyWith(note: t)),
                ),
              ],
            ),
          ),
          Column(
            children: [
              IconButton(
                key: Key('longer ${widget.number}'),
                tooltip: tr('Longer'),
                visualDensity: VisualDensity.compact,
                onPressed: sec < 60 ? () => seconds(sec + 0.5) : null,
                icon: const Icon(Icons.add, size: 16),
              ),
              Text(
                '${sec % 1 == 0 ? sec.toInt() : sec}s',
                key: Key('seconds ${widget.number}'),
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              IconButton(
                key: Key('shorter ${widget.number}'),
                tooltip: tr('Shorter'),
                visualDensity: VisualDensity.compact,
                onPressed: sec > 0.5 ? () => seconds(sec - 0.5) : null,
                icon: const Icon(Icons.remove, size: 16),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A storyboard page: the panels in rows of [columns], each with its
/// number, how long it lasts and its note underneath, as a PNG.
Future<Uint8List> composeBoard({
  required String title,
  required List<Uint8List> pictures,
  required List<ShotNote> notes,
  int columns = 3,
}) async {
  final images = <ui.Image>[];
  try {
    for (final f in pictures) {
      final codec = await ui.instantiateImageCodec(f);
      images.add((await codec.getNextFrame()).image);
    }
    if (images.isEmpty) throw StateError('no panels');
    const cell = 480.0, gap = 32.0, margin = 48.0, noteH = 120.0, head = 96.0;
    final aspect = images.first.height / images.first.width;
    final picH = cell * aspect;
    final cols = math.min(columns, images.length);
    final rows = (images.length / cols).ceil();
    final w = margin * 2 + cols * cell + (cols - 1) * gap;
    final h = margin * 2 + head + rows * (picH + noteH) + (rows - 1) * gap;
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFFFFFFFF));
    void text(String s, Offset at, double width, double size, {FontWeight weight = FontWeight.w400, int lines = 1}) {
      final b =
          ui.ParagraphBuilder(ui.ParagraphStyle(fontSize: size, fontWeight: weight, maxLines: lines, ellipsis: '…'))
            ..pushStyle(ui.TextStyle(color: const Color(0xFF1A1A1A), fontSize: size, fontWeight: weight))
            ..addText(s);
      final p = b.build()..layout(ui.ParagraphConstraints(width: width));
      canvas.drawParagraph(p, at);
    }

    final total = notes.fold(0.0, (t, n) => t + n.seconds);
    text(title, const Offset(margin, margin), w - margin * 2, 40, weight: FontWeight.w700);
    text('${images.length} panels · ${clock(total)}', const Offset(margin, margin + 50), w - margin * 2, 22);
    final frame = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = const Color(0xFF1A1A1A);
    var at = 0.0;
    for (final (i, img) in images.indexed) {
      final x = margin + (i % cols) * (cell + gap), y = margin + head + (i ~/ cols) * (picH + noteH + gap);
      final box = Rect.fromLTWH(x, y, cell, picH);
      canvas
        ..drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), box, Paint())
        ..drawRect(box, frame);
      final n = i < notes.length ? notes[i] : const ShotNote();
      text(
        '${i + 1}   ${clock(at)} – ${clock(at + n.seconds)}',
        Offset(x, y + picH + 8),
        cell,
        20,
        weight: FontWeight.w700,
      );
      if (n.note.isNotEmpty) text(n.note, Offset(x, y + picH + 38), cell, 18, lines: 3);
      at += n.seconds;
    }
    final image = await rec.endRecording().toImage(w.round(), h.round());
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return png!.buffer.asUint8List();
  } finally {
    for (final i in images) {
      i.dispose();
    }
  }
}
