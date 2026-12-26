# Aykitap — Reading Streak Backend Fixes

**Date:** 2026-12-05  
**Daily goal:** 15 minutes = **900 seconds**  
**Audience:** Backend developer

## 1. Problem and evidence

Users reported two symptoms:

- EPUB reading statistics appear inaccurate; one screenshot shows **16 pages / 47 minutes**.
- Another user says their **28-day streak disappeared**, although reading activity was recorded.

The page/minute ratio alone does not prove a server error. These are separate user reports. We have not inspected the affected accounts, server code, database or production logs, so the exact cause of the lost 28-day streak is **not confirmed**.

The mobile repository documents an API limitation that can break offline streak continuity: reports are credited to the **Ashgabat date when the server receives them**, with no supported way to credit the original reading date. Please verify that production follows this documented contract.

### Current API used by the app

Paths below are relative to the existing API base URL.

| Endpoint | Current purpose |
| --- | --- |
| `POST /streaks/report` | Submit incremental reading seconds and optional page count/book ID |
| `GET /streaks/me` | Return today's activity, week/month summaries, streak counts and reward rules |
| `GET /streaks/history?page=1&limit=30` | Return paginated daily history |

Current request example:

```json
{
  "seconds": 60,
  "pages": 1,
  "book_id": 123
}
```

`seconds` is a delta, not the user's lifetime total. `pages` and `book_id` are optional. The app normally reports every 60 seconds and sends the remaining seconds on pause/close. Failed reports are buffered locally and retried. The current contract defines neither an original reading date nor an idempotency key.

## 2. Required backend work

### A. Credit offline reading to the original day

**Failure scenario:** A user reads for 20 minutes on December 4 while offline. The phone reconnects on December 5. Crediting all 20 minutes to December 5 leaves December 4 incomplete and can break a valid streak.

Implement date-aware activity ingestion:

- Store both the activity time and server receipt time.
- Derive the reading day consistently in **`Asia/Ashgabat` (UTC+05:00)**, independently of server/phone timezone.
- Accept validated offline activity for its original day within an explicitly documented backfill window. The window length is a product/backend decision.
- Split activity crossing Ashgabat midnight into the appropriate days. Do not assign an entire cross-midnight session to one day.
- Recalculate affected daily totals, streaks and summaries when late activity is accepted, even when events arrive out of order.
- Return an explicit rejection reason for events outside the accepted window; do not silently move them to the receipt date.

**A mobile update will also be required.** The current queue stores aggregate pending seconds/pages, without per-day timestamps or event IDs. A backend change alone cannot recover the original dates of those legacy aggregates. Do not invent dates for them.

### B. Make reporting idempotent and transactional

A report may succeed on the server while its response is lost. Retrying that report must not count the same seconds/pages or grant the same reward again.

- Support a persistent, client-generated event ID or idempotency key, scoped to the authenticated user.
- Enforce uniqueness in the database, including for concurrent requests.
- An identical retry acknowledges the existing event without increasing totals. Reuse of the same ID with different activity data must produce a conflict/validation response.
- Apply event acceptance, daily totals, streak updates and reward ledger changes atomically, or through an equivalent durable processing design.
- For batches, return which events were accepted, already accepted, or rejected so the client can safely remove only acknowledged events.

The mobile client already serializes requests, but serialization cannot solve a lost-response retry without server-side deduplication.

### C. Verify the 15-minute streak calculation

Use these acceptance rules when auditing the implementation:

1. A day qualifies when accumulated active reading time is **at least 900 seconds**. Sum raw seconds first; do not round or truncate each small report into minutes before adding it.
2. A qualifying day does **not** require a minimum page count, a particular file format, or a catalogue book ID. Reading an imported local EPUB must count too.
3. Multiple reports, books and sessions contribute to the same user's daily total. Each day contributes at most one qualifying streak day.
4. If yesterday completed a 28-day streak and today is still in progress, retain **28** until today's deadline. Today's incomplete goal must not immediately reset the streak at midnight or on the first API call.
5. Completing today's goal then advances that example to **29**. An intervening, fully elapsed nonqualifying day breaks continuity unless valid late activity repairs it under the backfill policy.
6. Recalculate affected streaks after accepted backfills. Preserve the legitimate historical `best_streak`; do not reset it merely because the current streak breaks.
7. Ensure the actual backend configuration and returned `goal_min_minutes` agree with the **15-minute** product requirement.

These are required checks; we have not established which, if any, caused the reported 28-day loss.

### D. Keep API totals consistent

All three endpoints must reflect the same accepted activity and calculation rules:

- `today`, the matching `week` entry and the matching history row must agree on `seconds`, `minutes`, `pages` and `goal_met`.
- `current_streak` and `best_streak` must agree between report responses and `/streaks/me`.
- Monthly pages must equal the accepted page deltas for that month. `days_met` must equal the number of qualifying days, not the number of qualifying reports.
- Define minute rounding explicitly. Recommended: retain raw seconds and return `minutes = floor(total_seconds / 60)` for the requested period. Do not discard sub-minute reports. Monthly minutes can then differ from the sum of individually rounded daily minutes; document this distinction.
- Invalidate/update cached summaries after reports and backfills. A successful report followed by a GET must not return an older cached tally.
- Return daily dates consistently as `YYYY-MM-DD`; return the week Monday through Sunday with `weekday` values 1–7.

The client supplies page deltas. The backend should not infer EPUB pages from reading time or replace them with chapter counts. A low page count must not invalidate otherwise qualifying reading time.

### E. Keep rewards correct during retries and recovery

- Grant each applicable milestone once, with a durable uniqueness rule that also handles repeating reward cycles.
- Retries and recalculation must not grant the same balance/subscription reward twice.
- Reconcile existing reward records before repairing historical streaks. Do not blindly replay reward-granting side effects.
- Keep reward decisions server-authoritative and consistent with the returned reward rules.

## 3. Suggested API extension — proposal, not an existing endpoint

One compatible option is a new batch endpoint such as `POST /streaks/reports/batch`. Naming and schema should be agreed before implementation.

Example: an offline event read on December 4, uploaded on December 5:

```json
{
  "events": [
    {
      "event_id": "5f53eab4-7bc8-4ef2-9934-07758cbcecd2",
      "started_at": "2026-12-04T18:40:00Z",
      "ended_at": "2026-12-04T18:55:00Z",
      "seconds": 900,
      "pages": 16
    }
  ]
}
```

This segment belongs to **December 4, 23:40–23:55 in Ashgabat**, regardless of its receipt date. The server derives and validates its reading date. An imported book may omit `book_id`.

Contract requirements:

- Authenticate ownership; validate timestamps, nonnegative page counts, positive active duration and the permitted backfill range.
- Bound reported active seconds against the event's elapsed interval with a documented clock-skew tolerance. Define how overlapping activity from multiple devices is handled.
- Keep each event immutable and persist its ID/payload on the client before sending; retry exactly the same event.
- Acknowledge individual event IDs and return authoritative updated totals or provide a documented subsequent refresh.
- Preserve the existing endpoints/response fields for older app versions. Document legacy receipt-date behavior rather than claiming old clients support backdating.

## 4. Investigate and repair the reported 28-day loss

1. Identify the affected account through the original support ticket. Do not assume both screenshots refer to one account.
2. Compare daily raw seconds, `goal_met`, event/receipt dates, streak calculations and reward ledger entries around the break.
3. Check timezone boundaries, offline uploads, rounded-away short sessions, premature reset on an incomplete current day, duplicate retries and stale cache responses.
4. Rebuild the account's valid daily/streak totals from trustworthy retained activity. Record the correction and reconcile rewards once.
5. If historical timestamps/events were never retained, identify the missing evidence and arrange a support-approved correction. Do not claim exact automatic recovery from aggregate receipt-date totals alone.

## 5. Acceptance tests

| Scenario | Expected result |
| --- | --- |
| Daily total reaches 899 seconds | Goal is not met |
| Daily total reaches exactly 900 seconds | Goal is met; the day counts once |
| Many short reports sum to 900 seconds | Same result as one 900-second report |
| 900 seconds with zero pages or no `book_id` | Reading day qualifies |
| Yesterday ended at streak 28; today has 0–899 seconds | Current streak remains 28 while today is open |
| Same account reaches 900 seconds today | Current streak becomes 29 |
| A fully elapsed day is missed | Current continuity breaks; historical best is preserved |
| December 4 offline reading uploads December 5 | Valid activity is credited to December 4 |
| One active session crosses Ashgabat midnight | Its activity is split correctly between the two dates |
| Same event is retried or submitted concurrently | Seconds, pages and rewards are applied once |
| Existing event ID is reused with changed activity | Explicit conflict/validation response; no extra activity |
| Late events arrive out of order and repair a missing day | Daily, current/best streak and summaries are recalculated |
| Repaired activity crosses a reward milestone already paid | No duplicate reward |
| Activity crosses a week/month/year boundary | Day/week/month/history totals remain consistent |
| Report succeeds, then overview/history are fetched | All responses reflect the committed activity |
| Older app sends the existing report payload | Existing contract remains usable |

## 6. Mobile work already completed

Implemented in the app source; production rollout is separate:

- EPUB page statistics now use the visible text CFI instead of potentially repeated estimated page numbers; daily repeat-count prevention is retained.
- The local 15-minute goal and server reporting use the same measured foreground reading seconds. Loading/error/background time is excluded; duplicate resume/flush calls do not lose or double-send the same measured time.
- Local day boundaries are aligned with the documented Ashgabat server day.
- Successful report responses update the displayed daily/weekly/monthly/history state even when the initial overview is missing. Older in-flight responses cannot overwrite newer confirmed reports.
- The streak screen refreshes its overview when reopened.
- **60 focused automated tests passed.** The affected customer's production account/streak has not been repaired by these client changes.

Please provide the agreed offline event contract, backfill policy, idempotency behavior, test results and recovery outcome so the corresponding mobile queue migration can be implemented.
