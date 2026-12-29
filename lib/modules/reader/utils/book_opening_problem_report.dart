import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../core/localization/strings/profile_feedback_strings.dart';
import '../../../core/localization/strings/reader_strings.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/services/feedback_api_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_snackbar.dart';

/// A report the existing profile `/problems` endpoint can accept as plain
/// text. Never include the private absolute file path or a device identifier.
String formatBookOpeningProblemReport({
  required String bookTitle,
  required int bookId,
  required int? catalogueBookId,
  required String fileName,
  required int? fileBytes,
  required String device,
  required String os,
  required String lowRam,
  required String appVersion,
  required String buildNumber,
  required String buildMode,
  required DateTime at,
  String readerDiagnostics = '',
  bool failed = false,
}) {
  String short(String value, int limit) {
    final singleLine = value.replaceAll(RegExp(r'\s+'), ' ').trim();
    return singleLine.length <= limit
        ? singleLine
        : '${singleLine.substring(0, limit - 1)}…';
  }

  if (readerDiagnostics.isNotEmpty) {
    // Reserve room for the WebView version and load stage in the existing
    // 500-character report field. Never attach raw paths or book text.
    final report =
        '${failed ? 'EPUB opening failed.' : 'EPUB stalled at 92% for 20+ seconds.'}\n'
        'Book: ${short(bookTitle, 35)}; ID: $bookId/${catalogueBookId ?? '-'}\n'
        'File: ${short(fileName, 30)}; ${fileBytes ?? '?'} bytes\n'
        'Device: ${short(device, 30)}; ${short(os, 30)}; lowRAM: $lowRam\n'
        'App: ${short(appVersion, 15)}+${short(buildNumber, 10)} ($buildMode)\n'
        'Reader: ${short(readerDiagnostics, 160)}\n'
        'UTC: ${at.toUtc().toIso8601String()}';
    return report.length <= 500 ? report : report.substring(0, 500);
  }

  return '${failed ? 'Book opening failed.' : 'Book opening stalled at 92% for 20+ seconds.'}\n'
      'Book: ${short(bookTitle, 80)}; local ID: $bookId; '
      'catalogue ID: ${catalogueBookId ?? 'none'}\n'
      'File: ${short(fileName, 75)}; size: ${fileBytes ?? 'unknown'} bytes\n'
      'Device: ${short(device, 70)}; OS: ${short(os, 45)}; low RAM: $lowRam\n'
      'App: ${short(appVersion, 20)}+$buildNumber ($buildMode)\n'
      'Time UTC: ${at.toUtc().toIso8601String()}';
}

class BookOpeningProblemReport {
  BookOpeningProblemReport._();

  static Future<void> prompt(
    BuildContext context, {
    required String bookTitle,
    required int bookId,
    required int? catalogueBookId,
    required String bookPath,
    String readerDiagnostics = '',
    bool failed = false,
  }) async {
    final send = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(
            failed
                ? ReaderStrings.openingFailedTitle
                : ReaderStrings.openingStalledTitle,
            style: TextStyle(color: AppColors.white)),
        content: Text(
            failed
                ? ReaderStrings.openingFailedReportMessage
                : ReaderStrings.openingStalledMessage,
            style: TextStyle(color: AppColors.grey2)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(ReaderStrings.openingStalledLater),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(ReaderStrings.openingStalledSend,
                style: TextStyle(color: AppColors.primary)),
          ),
        ],
      ),
    );
    if (send != true || !context.mounted) return;

    try {
      final report = await _buildReport(
        bookTitle: bookTitle,
        bookId: bookId,
        catalogueBookId: catalogueBookId,
        bookPath: bookPath,
        readerDiagnostics: readerDiagnostics,
        failed: failed,
      );
      await FeedbackApiService.reportProblem(problem: report);
      if (context.mounted) {
        context
            .showAppSnackBar(ProfileFeedbackStrings.reportProblemSentSuccess);
      }
    } on ApiException catch (error) {
      if (context.mounted) {
        context.showAppSnackBar(error.message, isError: true);
      }
    } catch (_) {
      if (context.mounted) {
        context.showAppSnackBar(ReaderStrings.openingReportFailed,
            isError: true);
      }
    }
  }

  static Future<String> _buildReport({
    required String bookTitle,
    required int bookId,
    required int? catalogueBookId,
    required String bookPath,
    required String readerDiagnostics,
    required bool failed,
  }) async {
    var device = 'unknown';
    var os = Platform.operatingSystem;
    var lowRam = 'unknown';
    try {
      final info = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final android = await info.androidInfo;
        device = '${android.brand} ${android.model}';
        os =
            'Android ${android.version.release} (SDK ${android.version.sdkInt})';
        lowRam = android.isLowRamDevice.toString();
      } else if (Platform.isIOS) {
        final ios = await info.iosInfo;
        device = ios.utsname.machine;
        os = 'iOS ${ios.systemVersion}';
      }
    } catch (_) {
      // The report remains useful if device_info is unavailable.
    }

    var appVersion = 'unknown';
    var buildNumber = 'unknown';
    try {
      final app = await PackageInfo.fromPlatform();
      appVersion = app.version;
      buildNumber = app.buildNumber;
    } catch (_) {
      // Preserve the book and device details even if package_info fails.
    }

    int? fileBytes;
    try {
      fileBytes = await File(bookPath).length();
    } catch (_) {
      // The book may have disappeared from local storage during opening.
    }

    return formatBookOpeningProblemReport(
      bookTitle: bookTitle,
      bookId: bookId,
      catalogueBookId: catalogueBookId,
      fileName: bookPath.split(Platform.pathSeparator).last,
      fileBytes: fileBytes,
      device: device,
      os: os,
      lowRam: lowRam,
      appVersion: appVersion,
      buildNumber: buildNumber,
      buildMode:
          kReleaseMode ? 'release' : (kProfileMode ? 'profile' : 'debug'),
      at: DateTime.now(),
      readerDiagnostics: readerDiagnostics,
      failed: failed,
    );
  }
}
