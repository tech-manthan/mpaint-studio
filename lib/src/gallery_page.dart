import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/semantics.dart';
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
  const GalleryPage({
    super.key,
    required this.store,
    required this.current,
    required this.onSettings,
    this.onCurrentMoved,
    this.onExportAll,
  });
  final DrawingStore store;

  /// Exports these drawings, each as its own file, in one go.
  final Future<void> Function(List<File> drawings, String extension)? onExportAll;

  /// The drawing open now, shown with a mark.
  final File? current;
  final VoidCallback onSettings;

  /// Told at once when the open drawing is renamed (its new file) or
  /// deleted (null), so it is saved in the right place or not at all.
  final ValueChanged<File?>? onCurrentMoved;

  @override
  State<GalleryPage> createState() => _GalleryPageState();
}

/// Popping the gallery with one of these opens a drawing or starts one.
sealed class GalleryResult {}

class OpenDrawing extends GalleryResult {
  OpenDrawing(this.file);
  final File file;
}

/// Opens a file from elsewhere on the device (`.mpaint`, `.ora`, `.kra`,
/// `.psd`, `.psb`, `.png`, `.jpg`) as a new drawing in My drawings.
class ImportDrawing extends GalleryResult {
  ImportDrawing(this.path, this.name);
  final String path;
  final String name;
}

class StartDrawing extends GalleryResult {
  StartDrawing(this.spec);
  final NewDrawingSpec spec;
}

class _GalleryPageState extends State<GalleryPage> {
  List<DrawingEntry>? _entries;

  /// Asks which kind of file, then hands every drawing to be exported.
  Future<void> _exportAll() async {
    final entries = _entries;
    final export = widget.onExportAll;
    if (entries == null || export == null) return;
    final ext = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text('${tr('Export every drawing')} (${entries.length})'),
        children: [
          for (final (e, name) in [
            ('png', 'PNG pictures'),
            ('jpg', 'JPEG pictures, smaller'),
            ('psd', 'Photoshop files, with layers'),
            ('tif', 'TIFF files, for print'),
          ])
            SimpleDialogOption(onPressed: () => Navigator.pop(context, e), child: Text(tr(name))),
        ],
      ),
    );
    if (ext == null || !mounted) return;
    await export([for (final e in entries) e.file], ext);
  }

  int _deleted = 0;
  late File? _current = widget.current;

  @override
  void initState() {
    super.initState();
    unawaited(_reload());
  }

  Future<void> _reload() async {
    final e = await widget.store.list();
    final d = (await widget.store.trashed()).length;
    if (mounted) {
      setState(() {
        _entries = e;
        _deleted = d;
      });
    }
  }

  bool _isCurrent(File f) => f.path == _current?.path;

  void _moved(File from, File? to) {
    if (!_isCurrent(from)) return;
    _current = to;
    widget.onCurrentMoved?.call(to);
  }

  Future<void> _actions(DrawingEntry e) async {
    final c = StudioColors.of(context);
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: c.sheet,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SheetHead(tr(e.name), onClose: () => Navigator.pop(context)),
              for (final (id, icon, label) in [
                ('rename', 'text', 'Rename'),
                ('copy', 'copy', 'Make a copy'),
                ('versions', 'restore', 'Version history'),
                ('delete', 'trash', 'Delete'),
              ])
                ListTile(
                  leading: StudioIcon(icon, color: id == 'delete' ? c.accent : c.text),
                  title: Text(tr(label), style: TextStyle(color: id == 'delete' ? c.accent : c.text)),
                  onTap: () => Navigator.pop(context, id),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'rename':
        final name = await _askName(e.name);
        if (name == null || name.trim().isEmpty) return;
        final to = await widget.store.rename(e.file, name.trim());
        _moved(e.file, to);
      case 'copy':
        await widget.store.duplicate(e.file);
      case 'versions':
        await _versions(e);
      case 'delete':
        await widget.store.moveToTrash(e.file);
        _moved(e.file, null);
        _toast(tr('Moved to Recently deleted. It stays there for 30 days.'));
    }
    await _reload();
  }

  void _toast(String text) => ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(text)));

  Future<String?> _askName(String now) {
    final ctl = TextEditingController(text: now);
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('Rename drawing')),
        content: TextField(
          controller: ctl,
          autofocus: true,
          decoration: InputDecoration(hintText: tr('Name')),
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancel'))),
          TextButton(onPressed: () => Navigator.pop(context, ctl.text), child: Text(tr('Rename'))),
        ],
      ),
    );
  }

  Future<void> _versions(DrawingEntry e) async {
    final versions = await widget.store.versions(e.file);
    if (!mounted) return;
    final c = StudioColors.of(context);
    final picked = await showModalBottomSheet<DrawingEntry>(
      context: context,
      isScrollControlled: true,
      backgroundColor: c.sheet,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SheetHead(tr('Version history'), onClose: () => Navigator.pop(context)),
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    tr(
                      versions.isEmpty
                          ? 'No earlier versions yet. One is kept every ten minutes or so while you draw.'
                          : 'A version is kept every ten minutes or so while you draw. Opening one makes a copy, so nothing is lost.',
                    ),
                    style: TextStyle(fontSize: 13, color: c.text2),
                  ),
                ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final v in versions)
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: SizedBox.square(
                              dimension: 48,
                              child: ColoredBox(
                                color: StudioColors.paper,
                                child: FutureBuilder<Uint8List?>(
                                  future: readThumbnail(v.file),
                                  builder: (context, snap) => snap.data == null
                                      ? const SizedBox.expand()
                                      : Image.memory(snap.data!, fit: BoxFit.cover),
                                ),
                              ),
                            ),
                          ),
                          title: Text(tr(_Card.when(v.modified))),
                          trailing: Text(tr('Open a copy'), style: TextStyle(color: c.accent)),
                          onTap: () => Navigator.pop(context, v),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    final copy = await widget.store.openVersionAsCopy(picked.file, e.file);
    if (mounted) Navigator.pop(context, OpenDrawing(copy));
  }

  Future<void> _openFile() async {
    final file = await openFile(
      acceptedTypeGroups: [
        const XTypeGroup(
          label: 'Drawings',
          extensions: ['mpaint', 'ora', 'kra', 'psd', 'psb', 'png', 'jpg', 'jpeg'],
          uniformTypeIdentifiers: ['com.adobe.photoshop-image', 'public.png', 'public.jpeg', 'public.data'],
        ),
      ],
    );
    if (file == null || !mounted) return;
    final name = file.name.replaceAll(RegExp(r'\.[A-Za-z0-9]+$'), '');
    Navigator.pop(context, ImportDrawing(file.path, name));
  }

  Future<void> _showDeleted() async {
    await Navigator.push<void>(context, MaterialPageRoute(builder: (_) => RecentlyDeletedPage(store: widget.store)));
    await _reload();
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
                        ToolButton(
                          icon: 'folder',
                          label: tr('Open a file: Photoshop, Krita, OpenRaster or a picture'),
                          onPressed: () => unawaited(_openFile()),
                        ),
                        if (widget.onExportAll != null && (entries?.length ?? 0) > 1)
                          ToolButton(
                            icon: 'share',
                            label: tr('Export every drawing'),
                            onPressed: () => unawaited(_exportAll()),
                          ),
                        if (_deleted > 0)
                          ToolButton(icon: 'trash', label: tr('Recently deleted'), onPressed: _showDeleted),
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
                        open: _isCurrent(entries[i].file),
                        onTap: () => Navigator.pop(context, OpenDrawing(entries[i].file)),
                        onMore: () => unawaited(_actions(entries[i])),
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
  const _Card({required this.entry, required this.open, required this.onTap, this.onMore});
  final DrawingEntry entry;
  final bool open;
  final VoidCallback onTap;
  final VoidCallback? onMore;

  static String when(DateTime t) => _when(t);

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
      customSemanticsActions: onMore == null
          ? null
          : {CustomSemanticsAction(label: tr('More for this drawing')): onMore!},
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        onLongPress: onMore,
        onSecondaryTap: onMore,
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
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    FutureBuilder<Uint8List?>(
                      future: readThumbnail(entry.file),
                      builder: (context, snap) => snap.data == null
                          ? const SizedBox.expand()
                          : Image.memory(snap.data!, fit: BoxFit.cover, gaplessPlayback: true),
                    ),
                    if (onMore != null)
                      Positioned(
                        top: 4,
                        right: 4,
                        child: Material(
                          color: c.bar.withValues(alpha: 0.85),
                          shape: const CircleBorder(),
                          child: ToolButton(
                            icon: 'more',
                            label: tr('More for this drawing'),
                            size: 40,
                            onPressed: onMore,
                          ),
                        ),
                      ),
                  ],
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

/// Recently deleted: drawings kept for 30 days after they are deleted.
class RecentlyDeletedPage extends StatefulWidget {
  const RecentlyDeletedPage({super.key, required this.store});
  final DrawingStore store;

  @override
  State<RecentlyDeletedPage> createState() => _RecentlyDeletedPageState();
}

class _RecentlyDeletedPageState extends State<RecentlyDeletedPage> {
  List<TrashEntry>? _items;

  @override
  void initState() {
    super.initState();
    unawaited(_reload());
  }

  Future<void> _reload() async {
    final t = await widget.store.trashed();
    if (mounted) setState(() => _items = t);
  }

  int _daysLeft(TrashEntry t) => (keepDeleted - DateTime.now().difference(t.deleted)).inDays.clamp(0, 30);

  Future<void> _forever(TrashEntry t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('Delete for good?')),
        content: Text(
          tr('{name} will be gone from this device and can\'t be brought back.').replaceAll('{name}', t.name),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('Cancel'))),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text(tr('Delete'))),
        ],
      ),
    );
    if (ok != true) return;
    await widget.store.deleteForever(t);
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final items = _items;
    return Scaffold(
      backgroundColor: c.desk,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 12, 40),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    tr('Recently deleted'),
                    style: TextStyle(fontFamily: titleFont, fontSize: 28, fontWeight: FontWeight.w700, color: c.text),
                  ),
                ),
                ToolButton(icon: 'close', label: tr('Back to My drawings'), onPressed: () => Navigator.pop(context)),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 4, 8, 16),
              child: Text(
                tr('Deleted drawings stay here for 30 days, then they are removed for good.'),
                style: TextStyle(fontSize: 13, color: c.text2),
              ),
            ),
            if (items != null && items.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Text(tr('Nothing here'), style: TextStyle(color: c.text2)),
                ),
              ),
            for (final t in items ?? const <TrashEntry>[])
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox.square(
                    dimension: 52,
                    child: ColoredBox(
                      color: StudioColors.paper,
                      child: FutureBuilder<Uint8List?>(
                        future: readThumbnail(t.file),
                        builder: (context, snap) =>
                            snap.data == null ? const SizedBox.expand() : Image.memory(snap.data!, fit: BoxFit.cover),
                      ),
                    ),
                  ),
                ),
                title: Text(tr(t.name), maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(
                  tr('{days} days left').replaceAll('{days}', '${_daysLeft(t)}'),
                  style: TextStyle(color: c.text2),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ToolButton(
                      icon: 'restore',
                      label: tr('Put back'),
                      onPressed: () async {
                        await widget.store.restore(t);
                        await _reload();
                      },
                    ),
                    ToolButton(icon: 'trash', label: tr('Delete for good'), onPressed: () => unawaited(_forever(t))),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
