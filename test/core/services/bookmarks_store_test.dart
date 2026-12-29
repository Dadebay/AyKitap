import 'package:aykitap/core/services/bookmarks_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('positions compare by document order, not as text', () {
    int cmp(String a, String b) => BookmarksStore.compareCfi(a, b).sign;
    expect(cmp('epubcfi(/6/10!/4/2/1:9)', 'epubcfi(/6/10!/4/10/1:0)'), -1);
    expect(cmp('epubcfi(/6/10[ch9]!/4/2/1:9)', 'epubcfi(/6/10!/4/2/1:9)'), 0);
    expect(cmp('epubcfi(/6/12!/4/2/1:0)', 'epubcfi(/6/10!/4/90/1:0)'), 1);
  });

  test('a mark stays on its page when the page starts elsewhere', () async {
    SharedPreferences.setMockInitialValues({});
    final store = BookmarksStore.instance;
    Future<bool> toggle(String start, String end) => store.toggle(
        bookId: 5,
        bookTitle: 'T',
        cfi: start,
        endCfi: end,
        chapterTitle: '',
        progress: 0);
    expect(await toggle('epubcfi(/6/4!/4/6/1:40)', 'epubcfi(/6/4!/4/8/1:9)'),
        isTrue);

    // Reopened with a larger font: the page now starts and ends elsewhere.
    const start = 'epubcfi(/6/4!/4/4/1:0)', end = 'epubcfi(/6/4!/4/6/1:90)';
    expect(store.isBookmarked(5, start, endCfi: end), isTrue);
    expect(store.isBookmarked(5, end, endCfi: 'epubcfi(/6/4!/4/8/1:0)'),
        isFalse);
    expect(await toggle(start, end), isFalse);
    expect(store.forBook(5), isEmpty);
  });
}
