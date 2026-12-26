# Backend mobile-contract integration

Completed: 2026-12-06 (Asia/Ashgabat; work began December 5).

User supplied mobile-app-tasks.md and streak-apis.md from Downloads/Telegram Desktop and requested the corresponding mobile changes. Their QA credentials were not used or copied into the repository. No support message was sent to a real admin/customer during validation.

## Task coverage

| Backend task | Mobile outcome |
| --- | --- |
| 1. FCM registration | Existing boot/login/token-refresh registration retained; boot/login force a backend registration rather than trusting an old local sync marker. PATCH now supports explicit fcm_token:null. Manual logout unregisters before invalidating the session. Serialized registration/unregistration blocks queued token refreshes from reattaching after logout until the next login. |
| 2. Support conversations | Added Profile → Goldaw/Support with unread badge, newest-first conversation list, localized status labels, chat bubbles, generic support sender identity, local timestamps, pull-to-refresh, retry and composer. Closed conversations still accept messages. Existing problem form now validates 1–5000 trimmed characters and opens the returned conversation after creation. Automatic reader-opening error reports retain their existing reader flow and become visible in the support list. |
| 3. problem_reply push | FCM foreground replies refresh the badge and visible conversation. GET marks replies read; a subsequent unread refresh avoids racing an older count request. Android local notifications carry JSON and route taps; iOS retains native foreground presentation to avoid duplicate banners. Background/terminated FCM taps route through DeepLinkService. Links wait for the real app shell rather than opening over splash; signed-out support destinations wait for login. Returning to a covered support screen refreshes it. |
| 4. Offline streak events | EPUB/PDF/CBZ now persist immutable UUID events with UTC interval timestamps, measured active seconds, page deltas and optional real catalogue IDs. Imported local book hashes never become catalogue IDs. A serialized, account-scoped preferences queue persists before sending; requests contain at most 500 events. Accepted/duplicate/conflict/rejected results are terminal. Unknown/missing results and whole-request failures retain unacknowledged events. Conflicts/rejections log their reason. Retries reuse identical payloads across process restarts. |
| 4. Legacy migration | Old aggregate counters remain separate and use only POST /streaks/report, without invented dates. Large totals are chunked at 86400 seconds, and acknowledged totals are cleared so they do not replay on later syncs. Legacy owner tagging prevents another account uploading or erasing an owned buffer. Session changes do not replace the live queue serializer or allow old overview/history responses to refill the next account cache. |
| 4. New response fields/UI | Parse changed days, backfill_days, monthly raw seconds and authoritative streak totals. Update changed history/weekly days and known monthly baselines from batch results, then refresh exact aggregates. Whole-period raw seconds drive minute rounding. Daily home goal uses the configured backend target and confirmed total when pending events have drained; offline local progress remains visible while events await acknowledgment. Login refreshes the new account overview. |
| 5. Book file access | Verified: GET /books/file is only reached from download/open flow after a read action; book details do not prefetch it. No change was required. |
| 6. Subscription-only books | Existing is_subscription_only model/CTA/access rules retained. Added stale-state fallbacks: explicit subscription-only 400 during purchase opens subscription; Subscription required 403 during file opening offers subscription rather than a buy/top-up path. A subscription 403 does not trigger account-ban handling. |
| 7. Banned account | Only explicit 403 Account is banned triggers global handling, with localized text and account/cache cleanup; a signed-in banned flow removes protected navigation history. Login errors also show localized ban text. Responses sent with an older login token do not sign out a newly authenticated account. Ordinary 403s keep their own business-error behavior; no retry loop was added. |
| 8. Book deep link | Existing aykitap://book/<id> and Android/iOS scheme registration verified and retained. Support notification destinations were added alongside existing book/reader/streak routes. |
| 9. App activity | Existing app-wide AppActivityService already reports foreground activity every 60 seconds and a background residual, separately from reader-only streak time. Reviewed and retained. |
| 10. Subscription durations | Streak rewards/rules prefer subscription_days, with month_count only as a compatibility fallback. Reward text shows exact days, including 45-day subscriptions. Tariff labels/highlight derive from day_count/lengthInDays instead of trusting month_count. |

## Important ownership/compatibility choices

- Active reading events contain real interval timestamps. The server owns Ashgabat midnight splitting, overlap handling, seven-day acceptance and streak/reward recalculation; the client does not invent its own streak or backdate old aggregate totals.
- Existing legacy endpoint and keys remain usable for the transitional buffer. New timestamped events never join the legacy aggregate. Only acknowledged IDs are removed from the new queue.
- Downgrading does not erase the new event queue; a later compatible version can retry it under the server's acceptance policy. No destructive data contraction or book/note deletion was performed.
- Queue keys include the authenticated user ID. Unknown/anonymous queues are not reassigned to the next signed-in account. Existing untagged legacy totals can only be associated with the account present during their first migration; their original dates cannot be reconstructed.
- The backend remains authoritative for days, goal completion, current/best streak and rewards. The new implementation does not itself restore a specific customer's old 28-day streak outside what the backend accepts/recalculates.
- Both Material widget families and the Gilroy theme bridge remain in place. Reader opening animations, page navigation, book shelves and existing visual features were preserved.

## Validation

- Broad focused regression gate: 107 tests passed across event persistence/sync, legacy migration, account ownership, support APIs/screens, notifications/deep links, goals/streak state, reader lifecycle/counting, tariff plans and Gilroy fonts.
- Added old-session history isolation regression and reran its affected group: 19 passed. Together these cover 108 distinct tests.
- Final support input/navigation group: 9 passed after length-bound checks.
- Tests exercise: lost-response/network retry payload identity, final statuses, 500+1 batches, old totals above 86400, backfilled weekly/history updates despite a failed overview, corrupted queue preservation, closed-conversation replies, automatic conversation opening after creation, foreground reply reload/unread clearing and cold-start shell timing.
- API tests use fake HTTP adapters and token storage, not real customer data. Actual delivery from Firebase/backend/admin to a physical device was not tested.
- Focused analyzer: no errors or warnings; remaining informational messages concern braces/style. Full lib analysis also reports pre-existing unawaited-return warnings in device_fingerprint.dart and firebase_auth_client.dart; those unrelated files were not edited.
- Tracked edited files passed git diff --check.

Logs:
- /tmp/aykitap_backend_release_gate_tests.log
- /tmp/aykitap_backend_session_final_tests.log
- /tmp/aykitap_backend_support_final_tests.log
- /tmp/aykitap_backend_release_analyze.log
- /tmp/aykitap_release_2.0.4_build26.log

## Release artifact

Version/build: 2.0.4 (26), synchronized in Flutter/Android and Runner/widget configurations. No iOS archive or store submission was performed.

APK: /Users/dadebay/Downloads/Aykitap-2.0.4-build26-release.apk

Size: 106.9 MiB / approximately 112.0 MB.

SHA-256: 67bb21ae3779cb625a1e6cd6176e65421347f9dca7b4cf3265cb89a17d067d5c

Final build: flutter build apk --release --no-pub --build-name=2.0.4 --build-number=26; assembleRelease succeeded in 47.9 seconds.

Verified: native package/version; non-debuggable release mode; AOT libraries for arm64-v8a, armeabi-v7a and x86_64; ZIP integrity; v2 signature; 16 KB ZIP alignment; all four Gilroy font weights and regular alias with source-matching bytes; current EPUB JavaScript bytes.

Existing test/sideload signing configuration was retained. Previous test APKs in Downloads were not overwritten. No Android device was attached at final checks, so this APK was not installed or exercised on a phone.

## Remaining manual QA

1. Install the new APK, sign in, allow notifications and verify the backend conversation header shows a registered push token.
2. Create a support request, reply from the admin panel and check foreground chat/unread refresh, background tap and terminated-app tap.
3. Read offline, close/reopen, reconnect and verify original-day statistics through the new batch endpoint. Midnight/backfill policy is server-owned; use the backend's documented development clock controls for accelerated date tests rather than altering a real user's production records.
4. Check a 45-day subscription reward/plan and the explicit subscription-only 400/403 flows.
5. In a designated QA account, verify the banned-account message/sign-out and ordinary subscription denial behavior separately.
