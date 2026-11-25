import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../../core/localization/strings/library_strings.dart';
import '../../../core/models/own_book.dart';
import '../../../core/navigation/app_navigator.dart';
import '../../../core/services/analytics_service.dart';
import '../../../core/services/storage_cleaner.dart';
import '../../../core/services/own_books_store.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/stable_hash.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../../../core/widgets/own_book_spine_cover.dart';
import '../../main_nav/widgets/wheel_nav_bar.dart';
import '../../reader/provider/reader_provider.dart';
import '../../reader/utils/pdf_book_opener.dart';
import '../../reader/views/cbz_reader_screen.dart';
import '../../reader/views/reader_view.dart';
import 'shelf_delete.dart';
import 'shelf_grid.dart';

class OwnBooksTab extends StatefulWidget {
  const OwnBooksTab({super.key});

  @override
  State<OwnBooksTab> createState() => _OwnBooksTabState();
}

class _OwnBooksTabState extends State<OwnBooksTab> {
  final _store = OwnBooksStore.instance;
  bool _picking = false;

  @override
  void initState() {
    super.initState();
    _store.load();
  }

  Future<void> _pickFile() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final result = await FilePicker.platform.pickFiles(
          type: FileType.custom, allowedExtensions: ['epub', 'pdf', 'cbz']);
      final picked = result?.files.single;
      final path = picked?.path;
      if (picked == null || path == null) return;
      await _store.addFromPickedFile(sourcePath: path, fileName: picked.name);
    } catch (e) {
      if (mounted) {
        context.showAppSnackBar(LibraryStrings.fileAddError(e), isError: true);
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _openBook(OwnBook book) {
    AnalyticsService.instance
        .logBookOpened(id: book.id, format: book.format.name);
    switch (book.format) {
      case OwnBookFormat.pdf:
        openPdfBook(context,
            filePath: book.filePath,
            title: book.title,
            bookId: stableBookKey(book.id));
      case OwnBookFormat.cbz:
        context.push(CbzReaderScreen(
            filePath: book.filePath,
            title: book.title,
            bookId: stableBookKey(book.id)));
      case OwnBookFormat.epub:
        context.push(
          ChangeNotifierProvider(
            create: (_) => ReaderProvider(),
            child: ReaderScreen(
                bookPath: book.filePath,
                bookId: stableBookKey(book.id),
                bookTitle: book.title),
          ),
        );
    }
  }

  /// Imported files live only on this device, so unlike the API-backed
  /// shelves there's nothing to un-do server-side: confirming here deletes
  /// the copied file (and its CBZ/reflow caches) for good.
  Future<void> _confirmDelete(OwnBook book) async {
    // No `coverUrl` — an imported file has no artwork, so the dialog falls
    // back to its icon badge.
    final choice = await showShelfDeleteDialog(context,
        message: LibraryStrings.deleteOwnBookConfirm(book.title));
    if (choice != ShelfDeleteChoice.delete) return;
    await _store.remove(book.id);
    await StorageCleaner.sweepOrphans();
    if (mounted) {
      context.showAppSnackBar(LibraryStrings.bookDeleted(book.title));
    }
  }

  @override
  Widget build(BuildContext context) {
    final books = context.watch<OwnBooksStore>().books;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
          sliver: SliverToBoxAdapter(
              child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(LibraryStrings.addedBooks,
                  style: TextStyle(
                      color: AppColors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
            ],
          )),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          sliver: ShelfGridSliver(
            // Slot 0 is the "add file" tile, drawn as a book on the shelf.
            itemCount: books.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) {
                return _AddBookTile(picking: _picking, onTap: _pickFile);
              }
              final book = books[i - 1];
              return OwnBookSpineCover(
                key: ValueKey(book.id),
                book: book,
                onTap: () => _openBook(book),
                onLongPress: () => _confirmDelete(book),
              );
            },
          ),
        ),
        SliverPadding(
          // See [WheelNavBar.clearance] — the wheel is drawn over this content.
          padding: EdgeInsets.fromLTRB(
              20, 16, 20, WheelNavBar.clearance(context) + 16),
          sliver: SliverToBoxAdapter(
            child: Text(LibraryStrings.localOnlyNotice,
                style: TextStyle(color: AppColors.grey3, fontSize: 12.5)),
          ),
        ),
      ],
    );
  }
}

/// "Add file" slot that sits on the shelf like a book: same 0.62 footprint and
/// corner radius as [OwnBookSpineCover], flat translucent fill and a dashed
/// outline so it reads as an empty slot rather than a real cover.
class _AddBookTile extends StatelessWidget {
  final bool picking;
  final VoidCallback onTap;
  const _AddBookTile({required this.picking, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 0.62,
      child: GestureDetector(
        onTap: onTap,
        child: CustomPaint(
          foregroundPainter: _DashedRRectPainter(color: AppColors.primary),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(3),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (picking)
                  SizedBox(
                    width: 26,
                    height: 26,
                    child: CircularProgressIndicator(
                        color: AppColors.primary, strokeWidth: 2.5),
                  )
                else
                  HugeIcon(
                      icon: HugeIcons.strokeRoundedAdd01,
                      color: AppColors.primary,
                      size: 30),
                const SizedBox(height: 8),
                Text(
                  LibraryStrings.addFileTitle,
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      height: 1.2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  final Color color;
  const _DashedRRectPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(
          Offset.zero & size, const Radius.circular(3)));
    for (final metric in path.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 9) {
        canvas.drawPath(metric.extractPath(d, d + 5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRRectPainter old) => old.color != color;
}
