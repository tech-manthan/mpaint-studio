import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// A saved drawing in the app's own folder.
class DrawingEntry {
  const DrawingEntry(this.file, this.modified);
  final File file;
  final DateTime modified;

  String get name {
    final base = file.uri.pathSegments.last;
    return base.endsWith('.mpaint') ? base.substring(0, base.length - 7) : base;
  }
}

/// Where drawings and exports live: `Drawings/` and `Exports/` in the app's
/// documents folder. On iPad and iPhone the Files app shows that folder.
class DrawingStore {
  DrawingStore(this.root);

  final Directory root;

  static Future<DrawingStore> open() async {
    final docs = await getApplicationDocumentsDirectory();
    final store = DrawingStore(docs);
    await store.drawings.create(recursive: true);
    await store.exports.create(recursive: true);
    return store;
  }

  Directory get drawings => Directory('${root.path}/Drawings');
  Directory get exports => Directory('${root.path}/Exports');
  File get _last => File('${root.path}/.last-drawing');

  /// Saved drawings, newest first.
  Future<List<DrawingEntry>> list() async {
    final out = <DrawingEntry>[];
    await for (final f in drawings.list()) {
      if (f is File && f.path.endsWith('.mpaint')) {
        out.add(DrawingEntry(f, (await f.stat()).modified));
      }
    }
    out.sort((a, b) => b.modified.compareTo(a.modified));
    return out;
  }

  /// A file name for a new drawing that is not taken yet.
  File newDrawing() {
    for (var i = 1; ; i++) {
      final f = File('${drawings.path}/Drawing $i.mpaint');
      if (!f.existsSync()) return f;
    }
  }

  /// The timelapse frames of [drawing], in a hidden folder beside the
  /// drawings so the Files app shows only the drawings.
  Directory timelapseDir(File drawing) {
    final name = DrawingEntry(drawing, DateTime(0)).name;
    return Directory('${drawings.path}/.timelapse/$name');
  }

  /// Where an export of [drawing] with [extension] goes.
  File exportFile(File drawing, String extension) {
    final name = DrawingEntry(drawing, DateTime(0)).name;
    return File('${exports.path}/$name.$extension');
  }

  /// The drawing open last time, if it is still there.
  Future<File?> lastDrawing() async {
    try {
      final f = File((await _last.readAsString()).trim());
      return await f.exists() && f.parent.path == drawings.path ? f : null;
    } on FileSystemException {
      return null;
    }
  }

  Future<void> rememberLast(File f) => _last.writeAsString(f.path);
}
