# Separate Downloaded library shelf

- Connected the existing `DownloadedTab` to LibraryScreen as the second tab, immediately after Reading. All six labels and TabBarView children now match; Reading remains the default entry.
- The shelf loads downloaded file records and filters catalogue metadata against those records. A metadata-only entry is not displayed. Completed or removed downloads update the shelf through the existing stores.
- Reused the existing wooden shelves, recency sorting, local-file open flow, download removal and access rules. Existing localized Downloaded labels already cover tk/ru/tr/en. Imported books retain their Own Books tab.
- Added a widget test for metadata-only filtering, download completion, removal and the empty state. Updated the former five-tab test to reflect the requested separate shelf.
- Fixed the existing reading-sync test harness to provide both Material localization systems, matching the real app.
- The combined library/font test run passed all 8 tests. Analyzer had informational import/directive lints only; `git diff --check` passed.
- Existing covers show a lock when `BookAccessService.canRead` is false (no cached purchase or active premium access). No access policy was changed in this task.
- User requested to perform further app testing themselves. No new APK/store upload was performed.
