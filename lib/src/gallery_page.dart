import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:material_ui/material_ui.dart';

import 'drawing_store.dart';
import 'theme.dart';
import 'ui.dart';
import 'l10n.dart';

/// What a new drawing starts as.
class NewDrawingSpec {
  const NewDrawingSpec(this.width, this.height, this.paper);
  final int width, height;
  final Color paper;
}

/// My drawings: a grid of saved drawings, newest first, and New drawing.
class GalleryPage extends StatefulWidget {
  const GalleryPage({super.key, required this.store, required this.current, required this.onSettings});
  final DrawingStore store;

  /// The drawing open now, shown with a mark.
  final File? current;
  final VoidCallback onSettings;

  @override
  State<GalleryPage> createState() => _GalleryPageState();
}

/// Popping the gallery with one of these opens a drawing or starts one.
sealed class GalleryResult {}

class OpenDrawing extends GalleryResult {
  OpenDrawing(this.file);
  final File file;
}

class StartDrawing extends GalleryResult {
  StartDrawing(this.spec);
  final NewDrawingSpec spec;
}

class _GalleryPageState extends State<GalleryPage> {
  List<DrawingEntry>? _entries;

  @override
  void initState() {
    super.initState();
    widget.store.list().then((e) {
      if (mounted) setState(() => _entries = e);
    });
  }

  Future<void> _new() async {
    final spec = await showModalBottomSheet<NewDrawingSpec>(
      context: context,
      isScrollControlled: true,
      backgroundColor: StudioColors.of(context).sheet,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (_) => const NewDrawingSheet(),
    );
    if (spec != null && mounted) Navigator.pop(context, StartDrawing(spec));
  }

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final entries = _entries;
    final width = MediaQuery.sizeOf(context).width;
    final columns = (width / 200).floor().clamp(2, 6);
    return Scaffold(
      backgroundColor: c.desk,
      body: SafeArea(
        child: Stack(
          children: [
            CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 18, 12, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            tr('My drawings'),
                            style: TextStyle(
                              fontFamily: titleFont,
                              fontSize: 30,
                              fontWeight: FontWeight.w700,
                              color: c.text,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ),
                        if (Navigator.canPop(context))
                          ToolButton(
                            icon: 'close',
                            label: tr('Back to the drawing'),
                            onPressed: () => Navigator.pop(context),
                          ),
                        ToolButton(icon: 'gear', label: tr('Settings'), onPressed: widget.onSettings),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 4, 22, 16),
                    child: Text(
                      tr(
                        entries == null
                            ? ''
                            : '${entries.length} drawing${entries.length == 1 ? '' : 's'} · saved on this device',
                      ),
                      style: TextStyle(fontSize: 13, color: c.text2),
                    ),
                  ),
                ),
                if (entries != null)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
                    sliver: SliverGrid.builder(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        mainAxisSpacing: 20,
                        crossAxisSpacing: 14,
                        childAspectRatio: 0.74,
                      ),
                      itemCount: entries.length,
                      itemBuilder: (context, i) => _Card(
                        entry: entries[i],
                        open: entries[i].file.path == widget.current?.path,
                        onTap: () => Navigator.pop(context, OpenDrawing(entries[i].file)),
                      ),
                    ),
                  ),
              ],
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 26,
              child: Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(28), boxShadow: c.shadows),
                  child: StudioButton('New drawing', icon: 'plus', height: 56, onPressed: _new),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.entry, required this.open, required this.onTap});
  final DrawingEntry entry;
  final bool open;
  final VoidCallback onTap;

  static String _when(DateTime t) {
    final now = DateTime.now();
    final d = now.difference(t);
    if (d.inMinutes < 1) return 'Just now';
    if (d.inHours < 1) return '${d.inMinutes} min ago';
    if (d.inDays < 1 && now.day == t.day) return 'Today, ${t.hour}:${t.minute.toString().padLeft(2, '0')}';
    if (d.inDays < 2) return 'Yesterday';
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${months[t.month - 1]} ${t.day}';
  }

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    return Semantics(
      button: true,
      label: tr('${entry.name}, ${_when(entry.modified)}${open ? ', open now' : ''}'),
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: Container(
                decoration: BoxDecoration(
                  color: StudioColors.paper,
                  borderRadius: BorderRadius.circular(18),
                  border: open ? Border.all(color: c.accent, width: 2) : null,
                  boxShadow: [
                    BoxShadow(color: c.line, offset: const Offset(0, 1)),
                    const BoxShadow(color: Color(0x14000000), blurRadius: 16, offset: Offset(0, 6)),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: FutureBuilder<Uint8List?>(
                  future: readThumbnail(entry.file),
                  builder: (context, snap) => snap.data == null
                      ? const SizedBox.expand()
                      : Image.memory(snap.data!, fit: BoxFit.cover, gaplessPlayback: true),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    tr(entry.name),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.text),
                  ),
                  Text(tr(_when(entry.modified)), style: TextStyle(fontSize: 12, color: c.text2)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final _thumbs = <String, (DateTime, Future<Uint8List?>)>{};

/// The small picture a `.mpaint` file keeps (`thumb.png`), or null.
Future<Uint8List?> readThumbnail(File f) {
  final modified = f.statSync().modified;
  final cached = _thumbs[f.path];
  if (cached != null && cached.$1 == modified) return cached.$2;
  final future = () async {
    try {
      final bytes = await f.readAsBytes();
      final zip = ZipDecoder().decodeBytes(bytes);
      final entry = zip.findFile('thumb.png') ?? zip.findFile('preview.png');
      final data = entry?.readBytes();
      return data == null ? null : Uint8List.fromList(data);
    } on Object {
      return null;
    }
  }();
  _thumbs[f.path] = (modified, future);
  return future;
}

/// Size and paper for a new drawing.
class NewDrawingSheet extends StatefulWidget {
  const NewDrawingSheet({super.key});

  static const sizes = [
    ('Square', 2048, 2048),
    ('Phone wallpaper', 1080, 2400),
    ('A4 page', 2480, 3508),
    ('Wide', 3840, 2160),
  ];

  static const papers = [
    ('Warm', StudioColors.paper),
    ('White', Color(0xFFFFFFFF)),
    ('Grey', Color(0xFF9A9AA0)),
    ('Ink', Color(0xFF1D1D21)),
  ];

  @override
  State<NewDrawingSheet> createState() => _NewDrawingSheetState();
}

class _NewDrawingSheetState extends State<NewDrawingSheet> {
  var _size = 0;
  var _paper = 0;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    Widget option({required bool on, required VoidCallback onTap, required Widget child}) => Material(
      color: on ? c.accentSoft : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: on ? c.accent : c.line, width: 1.5),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6), child: child),
      ),
    );
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 5,
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(color: c.line, borderRadius: BorderRadius.circular(3)),
              ),
            ),
            SheetHead(tr('New drawing'), onClose: () => Navigator.pop(context)),
            const SectionLabel('Size'),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.2,
              children: [
                for (final (i, (name, w, h)) in NewDrawingSheet.sizes.indexed)
                  option(
                    on: _size == i,
                    onTap: () => setState(() => _size = i),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      spacing: 6,
                      children: [
                        Container(
                          width: 40 * w / (w > h ? w : h),
                          height: 40 * h / (w > h ? w : h),
                          decoration: BoxDecoration(
                            color: StudioColors.paper,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: c.text2, width: 1.5),
                          ),
                        ),
                        Text(tr(name), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                        Text(tr('$w × $h'), style: TextStyle(fontSize: 11, color: c.text2)),
                      ],
                    ),
                  ),
              ],
            ),
            const SectionLabel('Paper'),
            Row(
              spacing: 8,
              children: [
                for (final (i, (name, color)) in NewDrawingSheet.papers.indexed)
                  Expanded(
                    child: option(
                      on: _paper == i,
                      onTap: () => setState(() => _paper = i),
                      child: Column(
                        spacing: 6,
                        children: [
                          Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                              border: Border.all(color: const Color(0x26000000)),
                            ),
                          ),
                          Text(tr(name), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            StudioButton(
              'Start drawing',
              height: 52,
              onPressed: () {
                final (_, w, h) = NewDrawingSheet.sizes[_size];
                Navigator.pop(context, NewDrawingSpec(w, h, NewDrawingSheet.papers[_paper].$2));
              },
            ),
          ],
        ),
      ),
    );
  }
}
