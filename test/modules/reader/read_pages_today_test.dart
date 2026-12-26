import 'package:aykitap/core/utils/reading_day.dart';
import 'package:aykitap/modules/reader/utils/read_pages_today.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ReadPagesToday.resetForTest();
  });

  test('concurrent dwell callbacks count the same page only once', () async {
    final results = await Future.wait(
        List.generate(8, (_) => ReadPagesToday.markIfNew(1, 0)));
    expect(results.where((isNew) => isNew), hasLength(1));
  });

  test('preserves numeric page dedup from previous releases', () async {
    final day = readingDayKey().replaceAll('-', '');
    SharedPreferences.setMockInitialValues(
        {'read_pages_today_v1_2': '$day|0,1,2'});
    expect(await ReadPagesToday.markIfNew(2, 0), isFalse);
    expect(await ReadPagesToday.markIfNew(2, 3), isTrue);
  });

  test('CFIs with separators persist as safe, bounded identities', () async {
    const cfi = 'epubcfi(/6/2!/4/2,/1:0,/1:100)';
    expect(await ReadPagesToday.markIfNew(3, 10, locationKey: cfi), isTrue);
    ReadPagesToday.resetForTest();
    expect(await ReadPagesToday.markIfNew(3, 11, locationKey: cfi), isFalse);
    expect(await ReadPagesToday.markIfNew(3, 11, locationKey: '$cfi/next'),
        isTrue);
  });
}
