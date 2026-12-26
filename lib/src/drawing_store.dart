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

/// A drawing in Recently deleted.
class TrashEntry {
  const TrashEntry(this.file, this.name, this.deleted);
  final File file;

  /// The drawing's name before it was deleted.
  final String name;
  final DateTime deleted;
}

/// How long deleted drawings are kept.
const keepDeleted = Duration(days: 30);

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
    await store.emptyOldTrash();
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

  // Version history.

  /// Where earlier versions of [drawing] are kept, newest named last.
  Directory versionsDir(File drawing) {
    final name = DrawingEntry(drawing, DateTime(0)).name;
    return Directory('${drawings.path}/.versions/$name');
  }

  /// Earlier versions of [drawing], newest first.
  Future<List<DrawingEntry>> versions(File drawing) async {
    final dir = versionsDir(drawing);
    if (!await dir.exists()) return [];
    final out = <DrawingEntry>[];
    await for (final f in dir.list()) {
      if (f is File && f.path.endsWith('.mpaint')) out.add(DrawingEntry(f, (await f.stat()).modified));
    }
    out.sort((a, b) => b.modified.compareTo(a.modified));
    return out;
  }

  /// Keeps a copy of [drawing] as a version, unless the newest version is
  /// younger than [every]. Keeps the [keep] newest versions.
  Future<bool> saveVersion(
    File drawing, {
    Duration every = const Duration(minutes: 10),
    int keep = 30,
    DateTime? now,
  }) async {
    if (!await drawing.exists()) return false;
    final at = now ?? DateTime.now();
    final existing = await versions(drawing);
    if (existing.isNotEmpty && at.difference(existing.first.modified) < every) return false;
    final dir = versionsDir(drawing);
    await dir.create(recursive: true);
    String two(int v) => v.toString().padLeft(2, '0');
    final stamp = '${at.year}-${two(at.month)}-${two(at.day)} ${two(at.hour)}.${two(at.minute)}.${two(at.second)}';
    final copy = await drawing.copy('${dir.path}/$stamp.mpaint');
    await copy.setLastModified(at);
    for (final old in [...existing].skip(keep - 1)) {
      await old.file.delete();
    }
    return true;
  }

  /// A new drawing made from an earlier version of [drawing].
  Future<File> openVersionAsCopy(File version, File drawing) async {
    final name = DrawingEntry(drawing, DateTime(0)).name;
    final stamp = DrawingEntry(version, DateTime(0)).name;
    return version.copy(_free('$name ($stamp)').path);
  }

  // Rename, copy and delete.

  /// A file in Drawings named [name], or [name] 2, 3 and on if taken.
  File _free(String name) {
    final clean = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), ' ').trim();
    final base = clean.isEmpty ? 'Drawing' : clean;
    var f = File('${drawings.path}/$base.mpaint');
    for (var i = 2; f.existsSync(); i++) {
      f = File('${drawings.path}/$base $i.mpaint');
    }
    return f;
  }

  /// Renames [drawing] and its timelapse and versions. Returns the new file.
  Future<File> rename(File drawing, String name) async {
    final old = DrawingEntry(drawing, DateTime(0)).name;
    if (name.trim() == old) return drawing;
    final to = _free(name);
    final moved = await drawing.rename(to.path);
    final newName = DrawingEntry(moved, DateTime(0)).name;
    for (final kind in ['.timelapse', '.versions']) {
      final dir = Directory('${drawings.path}/$kind/$old');
      if (await dir.exists()) await dir.rename('${drawings.path}/$kind/$newName');
    }
    return moved;
  }

  /// A free file in Drawings for a drawing called [name].
  File newDrawingNamed(String name) => _free(name);

  /// A copy of [drawing] beside it.
  Future<File> duplicate(File drawing) async =>
      drawing.copy(_free('${DrawingEntry(drawing, DateTime(0)).name} copy').path);

  Directory get trash => Directory('${drawings.path}/.trash');

  /// Moves [drawing] to Recently deleted, with its timelapse and versions.
  Future<void> moveToTrash(File drawing, {DateTime? now}) async {
    final name = DrawingEntry(drawing, DateTime(0)).name;
    final stem = '$name~${(now ?? DateTime.now()).millisecondsSinceEpoch}';
    await trash.create(recursive: true);
    await drawing.rename('${trash.path}/$stem.mpaint');
    for (final kind in ['.timelapse', '.versions']) {
      final dir = Directory('${drawings.path}/$kind/$name');
      if (await dir.exists()) {
        await Directory('${trash.path}/$kind').create(recursive: true);
        await dir.rename('${trash.path}/$kind/$stem');
      }
    }
  }

  /// Drawings in Recently deleted, most recently deleted first.
  Future<List<TrashEntry>> trashed() async {
    if (!await trash.exists()) return [];
    final out = <TrashEntry>[];
    await for (final f in trash.list()) {
      if (f is! File || !f.path.endsWith('.mpaint')) continue;
      final stem = DrawingEntry(f, DateTime(0)).name;
      final cut = stem.lastIndexOf('~');
      final ms = cut < 0 ? null : int.tryParse(stem.substring(cut + 1));
      final deleted = ms == null ? (await f.stat()).modified : DateTime.fromMillisecondsSinceEpoch(ms);
      out.add(TrashEntry(f, cut < 0 ? stem : stem.substring(0, cut), deleted));
    }
    out.sort((a, b) => b.deleted.compareTo(a.deleted));
    return out;
  }

  /// Puts a deleted drawing back in Drawings. Returns where it went.
  Future<File> restore(TrashEntry t) async {
    final stem = DrawingEntry(t.file, DateTime(0)).name;
    final moved = await t.file.rename(_free(t.name).path);
    final name = DrawingEntry(moved, DateTime(0)).name;
    for (final kind in ['.timelapse', '.versions']) {
      final dir = Directory('${trash.path}/$kind/$stem');
      if (await dir.exists()) {
        await Directory('${drawings.path}/$kind').create(recursive: true);
        await dir.rename('${drawings.path}/$kind/$name');
      }
    }
    return moved;
  }

  /// Deletes a drawing from Recently deleted for good.
  Future<void> deleteForever(TrashEntry t) async {
    final stem = DrawingEntry(t.file, DateTime(0)).name;
    if (await t.file.exists()) await t.file.delete();
    for (final kind in ['.timelapse', '.versions']) {
      final dir = Directory('${trash.path}/$kind/$stem');
      if (await dir.exists()) await dir.delete(recursive: true);
    }
  }

  /// Deletes for good what was deleted more than [keepDeleted] ago.
  Future<void> emptyOldTrash({DateTime? now}) async {
    final at = now ?? DateTime.now();
    for (final t in await trashed()) {
      if (at.difference(t.deleted) > keepDeleted) await deleteForever(t);
    }
  }
}
