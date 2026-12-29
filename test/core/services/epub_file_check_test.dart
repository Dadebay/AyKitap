import 'dart:io';

import 'package:archive/archive.dart';
import 'package:aykitap/core/services/downloaded_files_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('epub_check'));
  tearDown(() => dir.deleteSync(recursive: true));

  Future<bool> check(List<int> bytes) {
    final file = File('${dir.path}/b.epub')..writeAsBytesSync(bytes);
    return isEpubFile(file.path);
  }

  List<int> zip(String name) => ZipEncoder().encode(Archive()
    ..addFile(ArchiveFile.string(name, '<container/>'))
    ..addFile(ArchiveFile.string('chapter.xhtml', 'text ' * 500)));

  test('only a whole EPUB passes', () async {
    final epub = zip('META-INF/container.xml');
    expect(await check(epub), isTrue);
    expect(await check(epub.sublist(0, epub.length - 30)), isFalse);
    expect(await check(zip('page1.jpg')), isFalse);
    expect(await check('<html>error</html>'.codeUnits), isFalse);
    expect(await check(const []), isFalse);
    expect(await isEpubFile('${dir.path}/none.epub'), isFalse);
  });
}
