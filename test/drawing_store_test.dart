import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mpaint_studio/src/drawing_store.dart';

void main() {
  late Directory root;
  late DrawingStore store;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('mpaint-store');
    store = DrawingStore(root);
    await store.drawings.create(recursive: true);
  });

  tearDown(() => root.delete(recursive: true));

  File drawing(String name, [String body = 'a']) =>
      File('${store.drawings.path}/$name.mpaint')..writeAsStringSync(body);

  test('versions are kept every so often and opened as a copy', () async {
    final f = drawing('Cat');
    final t0 = DateTime(2026, 12, 26, 10);
    expect(await store.saveVersion(f, now: t0), isTrue);
    expect(await store.saveVersion(f, now: t0.add(const Duration(minutes: 3))), isFalse, reason: 'too soon');
    f.writeAsStringSync('b');
    expect(await store.saveVersion(f, now: t0.add(const Duration(minutes: 11))), isTrue);
    final v = await store.versions(f);
    expect(v, hasLength(2));
    expect(v.first.file.readAsStringSync(), 'b', reason: 'newest first');
    final copy = await store.openVersionAsCopy(v.last.file, f);
    expect(copy.readAsStringSync(), 'a');
    expect(copy.path, contains('Cat (2026-12-26 10.00.00)'));
    // Only the newest few are kept.
    for (var i = 2; i < 8; i++) {
      await store.saveVersion(f, now: t0.add(Duration(minutes: 11 * i)), keep: 4);
    }
    expect(await store.versions(f), hasLength(4));
  });

  test('rename and duplicate carry versions and avoid taken names', () async {
    final f = drawing('Cat');
    drawing('Dog');
    await store.saveVersion(f);
    final renamed = await store.rename(f, 'Dog');
    expect(renamed.path, endsWith('Dog 2.mpaint'));
    expect(await store.versions(renamed), hasLength(1));
    expect(await store.versions(f), isEmpty);
    final copy = await store.duplicate(renamed);
    expect(copy.path, endsWith('Dog 2 copy.mpaint'));
    expect((await store.list()).length, 3);
    expect((await store.rename(copy, 'a/b')).path, endsWith('a b.mpaint'));
  });

  test('deleted drawings wait in Recently deleted, then go', () async {
    final f = drawing('Cat', 'meow');
    await store.saveVersion(f);
    final t0 = DateTime(2026, 12, 1);
    await store.moveToTrash(f, now: t0);
    expect(await store.list(), isEmpty);
    var trashed = await store.trashed();
    expect(trashed.single.name, 'Cat');
    expect(trashed.single.deleted, t0);
    drawing('Cat', 'new');
    final back = await store.restore(trashed.single);
    expect(back.path, endsWith('Cat 2.mpaint'));
    expect(back.readAsStringSync(), 'meow');
    expect(await store.versions(back), hasLength(1));
    expect(await store.trashed(), isEmpty);

    await store.moveToTrash(back, now: t0);
    await store.emptyOldTrash(now: t0.add(const Duration(days: 29)));
    expect(await store.trashed(), hasLength(1));
    await store.emptyOldTrash(now: t0.add(const Duration(days: 31)));
    expect(await store.trashed(), isEmpty);

    await store.moveToTrash(drawing('Owl'));
    trashed = await store.trashed();
    await store.deleteForever(trashed.single);
    expect(await store.trashed(), isEmpty);
  });
}
