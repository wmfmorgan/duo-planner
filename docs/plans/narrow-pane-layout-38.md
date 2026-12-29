# Narrow-pane two-pane layout plan (#38)

Plan only. This PR adds no Swift. The build PR implements the locked ruling.

Base is `main` at `b9e6968` (PR #37 merged). Issue #38 is open. No open pull request and no remote branch named `fix/v2-narrow-pane-layout` existed when this plan was written. This work is not merged.

Locked sources:

- Mugatu UX ruling, 2026-12-29, 2:06 PM CT, restated in the kickoff for #38
- `docs/ux/duo-planner-v2.md` §3.1 (two-pane spread stays; panes never merge)
- Issue #38 known limitations from PR #37

Cloud agents cannot compile the app target. The MacBook gate builds and runs app tests.

## What changes

Narrow two-pane means a pane's content width is under `320pt`. Content width is the laid-out pane width from `SpreadLayout` (`first.width` or `second.width`). Panes stay two panes. They never collapse to one column.

On a narrow pane, Today lays out each pane on its own. No control spans the gutter. Text insets `20pt` from both pane edges, including the gutter side. Shared-row controls move to their own row before text wraps. Text wraps only between words and never hyphenates.

Wide two-pane (`>= 320pt` pane width) keeps the current spanning header, `24pt` outer margins, and `16pt` gutter margins.

## Landing order

One build PR. Estimated hand-written production churn is **312** (additions + deletions). That is under the 380 cap and near the ~300 target. Tests, docs, `project.pbxproj`, and `ci.yml` are excluded from the count.

If the build run measures production churn over 380, split as follows. Each slice is independently shippable off `main`.

| Id | Lands | Depends on | Production files | Estimate |
| --- | --- | --- | --- | --- |
| A | First if split | `main` | Header, gutter, insets, Rollover entry, banner, Quick-Add, docs §3.1, review-sheet nit | ~210 |
| B | Second if split | `main` (does not wait for A) | Goal rows and calendar event blocks | ~102 |

```
main b9e6968
  -> one build PR (estimate 312)
fallback if measured churn > 380
  -> A header, gutter, insets, Rollover, banner, Quick-Add
  -> B goal rows and calendar blocks
```

A and B share no production files except the narrow-pane width check. If split, each slice copies that one check rather than waiting.

## Narrow-pane trigger

Read pane width from `@Environment(\.displayPosture)`. When posture is `.unfolded` and either pane width is `< 320`, apply the narrow rules to that pane. Stacked horizontal-fold panes use the same width test on each pane's width.

Do not key the rules on device name, orientation, or Dynamic Type alone. Accessibility size and regular size both use the width test. The ruling then applies different chrome per size class.

`TwoPageSpreadShell` keeps two panes and the gutter. Do not merge panes.

## Files and views

Production (counted):

| File | Views and types |
| --- | --- |
| `Apps/DuoPlannerApp/DuoPlannerApp/TodaySpreadView.swift` | `TodaySpreadView`, `TodayHeaderView`, `TodayPaneMargins` |
| `Apps/DuoPlannerApp/DuoPlannerApp/TodayRolloverViews.swift` | `TodayRolloverCountLabel`, `TodayRolloverBanner` |
| `Apps/DuoPlannerApp/DuoPlannerApp/TodayGoalsTasksPane.swift` | Quick-Add, `goalRow`, Goals pane last row |
| `Apps/DuoPlannerApp/DuoPlannerApp/TodayCalendarTimelinePane.swift` | `eventBlock` |
| `Apps/DuoPlannerApp/DuoPlannerApp/TodayRolloverReviewSheet.swift` | `summaryRow` dot alignment (deferred nit) |
| `Apps/DuoPlannerApp/DuoPlannerApp/DisplayPosture.swift` | optional `SpreadLayout` helper for pane width `< 320` |

Docs (excluded from the cap):

| File | Change |
| --- | --- |
| `docs/ux/duo-planner-v2.md` | Add the verbatim §3.1 paragraph below. Add a changelog line. |

Tests (excluded from the cap):

| File | Change |
| --- | --- |
| `Apps/DuoPlannerApp/DuoPlannerAppUITests/TodayRolloverUITests.swift` | Rewrite `testAccessibilitySideBySideHasOneCountInRightPane`. Add pane-bounds UI test. Keep VoiceOver checks. |
| `Apps/DuoPlannerApp/DuoPlannerAppTests/TodayHeaderTests.swift` | Narrow-pane header, insets, no gutter span |
| `Apps/DuoPlannerApp/DuoPlannerAppTests/TodayRolloverTests.swift` | AX N>0 hides pill; N=0 button in Goals pane; banner wrap |
| `Apps/DuoPlannerApp/DuoPlannerAppTests/TodayGoalsTasksTests.swift` | Quick-Add full-width row; goal row `ViewThatFits` |
| `Apps/DuoPlannerApp/DuoPlannerAppTests/TodayCalendarTimelineTests.swift` | Time above title; two-line wrap; block grows |
| `Apps/DuoPlannerApp/DuoPlannerAppTests/TodayRolloverReviewTests.swift` | Summary dot still sits on the first line after the nit |

Do not edit `DuoPlannerSchemaV1`, `DuoPlannerSchemaV2.swift`, or the top-level `GoalRecord.swift`. Do not add SwiftUI, SwiftData, CloudKit, UIKit, or EventKit to `DuoPlannerCore`. Do not use `minimumScaleFactor`. Light mode only.

`TodayOnePaneView` is out of scope. One-pane layouts keep current chrome.

## Approach by rule

### Shared wrap and hyphenation

Apply to header, banner, Quick-Add placeholder, goal titles, and calendar titles in a narrow pane.

- Wrap with `.fixedSize(horizontal: false, vertical: true)` so a line can grow downward.
- Do not use `.fixedSize()` with no arguments on `Today`. That call is why `Today` currently overflows the left pane and clips at the gutter.
- Keep each word intact. If SwiftUI still hyphenates on the MacBook gate, wrap with a word-preserving layout that measures whole words. Do not insert hyphens. Do not shrink type with `minimumScaleFactor`.

### Rule 1. Nothing spans the gutter. Header in the left pane. 20pt insets.

Applies at accessibility sizes and at regular sizes in narrow two-pane.

Current regular two-pane draws `TodayHeaderView` as a spanning header. `SpreadPaneLayout` places that header across both panes, so `Today` can clip at the gutter. Current `TodayPaneMargins` uses `24pt` outside and `16pt` at the gutter.

Build:

- When either pane is narrow, `TodaySpreadView` stops passing a spanning header into `TwoPageSpreadShell`.
- Put `TodayHeaderView` at the top of the left pane only, leading-aligned. At accessibility sizes the header already scrolls in the left pane. Keep that. Drop the spanning header at regular narrow sizes too.
- With no spanning header, the vertical gutter runs the full content height, matching the current accessibility side-by-side rule.
- `TodayPaneMargins` uses `20pt` leading and `20pt` trailing on both panes when that pane is narrow. Header margins match.
- Wide panes keep `24pt` / `16pt`.

### Rule 2. Header type steps down. Header chrome caps at accessibility3.

Applies at accessibility sizes in narrow two-pane.

- `Today` uses `.headline`. The date uses `.title3.weight(.semibold)`. Both wrap only between words.
- Cap header chrome with `.dynamicTypeSize(...DynamicTypeSize.accessibility3)`: header, banner, Quick-Add, and the Rollover entry.
- Do not cap goal titles or calendar content.
- If a single word still does not fit at accessibility3, step the cap to accessibility2. The §3.1 lock text allows that step. Rule 3 already names accessibility2 for the Rollover word.

Wide two-pane keeps `.largeTitle.bold()` for `Today` and `.subheadline` for the date.

### Rule 3. Rollover entry at accessibility sizes in narrow two-pane.

Current AX side-by-side puts `TodayRolloverCountLabel` at the top of the right pane. `Rollover (2)` overflows the ~`210pt` right pane. `testAccessibilitySideBySideHasOneCountInRightPane` records that overflow with a strict `XCTExpectFailure`.

Build:

- When N > 0, hide the header pill. The count lives only in the amber banner. Banner `Review` still opens D14 (`PlannerRouter.present(.rolloverReview)`).
- When N = 0, hide the header pill. Put a plain `#1D4ED8` semibold `Rollover` text button as the last row of the Goals pane, leading-aligned, `44pt` hit target. Reuse `today-rollover-count`. VoiceOver label and hint stay `TodayRolloverCopy.header(0)` and `TodayRolloverCopy.pillHint(0)`, the same as the quiet pill.
- The word `Rollover` must fit the `170pt` content width at AX XL under the cap (`210pt` pane minus `20pt` + `20pt`). If it does not fit at accessibility3, cap that button at accessibility2. Never break the word.

At regular sizes the header pill stays. Rule 9 keeps the pill. Place it so it does not span the gutter: trailing edge of the right pane, inside the `20pt` inset.

### Rule 4. Banner wrap.

Applies at accessibility sizes and at regular sizes in narrow two-pane.

Current `TodayRolloverBanner` can keep `Review` on the same row as the text, and the text can hyphenate (`unfin-/ished`).

Build:

- No hyphenation.
- Glyph on its own line.
- Banner text wraps between words under the glyph.
- `Review` sits below the text.
- Use the existing `bannerAccessibility` stack as the narrow-pane layout at both size classes. Drop the same-row `bannerRow` path when the pane is narrow.
- `bannerTextKeepsWidthAndReviewDoesNotOverlapAtNarrowPane` currently allows `Review` trailing or below. Tighten it to below-only for the `210pt` host.

### Rule 5. Calendar event blocks.

Applies at accessibility sizes in narrow two-pane. Goal titles and calendar content are not type-capped.

Current `eventBlock` draws the title, then the time, with `lineLimit(2)`, inside a height taken from event duration (`CalendarTimelineLayout.hourHeight` is `56`).

Build:

- Time on its own line above the title.
- Title wraps between words up to 2 lines, then tail-truncates.
- VoiceOver label keeps the full title (`TodayCalendarTimelinePane.accessibilityLabel` already uses the full title).
- The block grows taller than the duration height when the stacked time and title need more room. Later events may overlap. Follow the ruling. Do not change `CalendarTimelineLayout` in core unless the MacBook gate shows the view cannot grow without it.

All-day chips are out of this rule unless a narrow-pane screenshot shows the same clip.

### Rule 6. Quick-Add at accessibility sizes in narrow two-pane.

Current Quick-Add is an `HStack` of the field and the `Add` button. The placeholder collapses (`A/dd`).

Build:

- Quick-Add field gets its own full-width row.
- The `Add` button gets the next row. The two never share a row.
- Placeholder `Add today's goal…` wraps between words.

### Rule 7. Quick-Add at regular sizes in narrow two-pane.

Build:

- Quick-Add field gets its own full-width row with `.layoutPriority(1)`.
- Placeholder shows in full. Tail-truncate only if that full row cannot hold `Add today's goal…`. This is the `+ A` fix.
- Keep the `Add` button on its own row so the field row stays full width.

Wide two-pane keeps the current field-and-button row.

### Rule 8. Goal rows at regular sizes in narrow two-pane.

Current `goalRow` uses `ViewThatFits` for title plus domain pill. The first candidate is an `HStack` whose title can wrap, so `ViewThatFits` accepts a squeezed title and the title breaks one word per line. Progress already sits below the title.

Build:

- First candidate: title, domain pill, and progress on one line. Give the title `.fixedSize(horizontal: true, vertical: false)` in that candidate only, so `ViewThatFits` rejects the row when the three items do not fit.
- Second candidate: title on the first line at full width, wrapping between words. Domain pill and progress move to a second line under the title.
- Keep the leading status menu.

### Rule 9. Regular sizes reuse rules 1 and 4. Header pill stays.

At regular sizes in narrow two-pane:

- Apply rule 1 (no gutter span, header in the left pane, `20pt` insets).
- Apply rule 4 (banner wrap).
- Keep the header pill as it is today: capsule, count in the label when N > 0, quiet `Rollover` when N = 0. Do not move N = 0 to the Goals-pane text button at regular sizes.

### Deferred nit

In `TodayRolloverReviewSheet.summaryRow`, replace `UIFont.preferredFont(forTextStyle: .body).capHeight` in the dot `alignmentGuide` with `@ScaledMetric(relativeTo: .body)` or the label's baseline. Drop `import UIKit` from that file. `TodayCalendarTimelinePane` still needs UIKit for Settings. Include the nit in the build PR. Estimated cost is 12 lines.

## Docs

Add this paragraph to `docs/ux/duo-planner-v2.md` §3.1, verbatim:

Two-pane postures never collapse to one column. When a pane's content width is under 320pt, each pane lays out independently. No element spans the gutter, and text insets 20pt from both pane edges. Controls that share a row move to their own row before any text wraps. Text wraps only between words and never hyphenates. At accessibility sizes, header chrome caps at accessibility3 (stepping lower only if a single word still doesn't fit), and a nonzero rollover count lives in the banner instead of the header.

Leave the existing `24pt` / `16pt` margin sentences in place for panes at or above `320pt`. The new paragraph is the narrow-pane exception.

## Tests

Remove the strict `XCTExpectFailure` in `testAccessibilitySideBySideHasOneCountInRightPane`. Rewrite that test for the new behavior:

- Seed N = 2, AX XL, two-pane. Assert `today-rollover-count` is absent. Assert the banner shows the count. Assert `Review` opens Rollover Review (D14).
- Seed N = 0, AX XL, two-pane. Assert the `Rollover` text button exists, sits inside the Goals pane (`spread-second`) bounds, has a hit target of at least `44pt`, and keeps the quiet-pill VoiceOver label and hint.

Add a UI test that launches AX XL two-pane and regular two-pane, then asserts that no text frame (`staticTexts`, and the Quick-Add field) crosses its pane bounds (`spread-first` or `spread-second`). Scroll each pane so off-screen text is measured after it is brought on screen, or assert only hittable text. Fail if a frame's `minX` or `maxX` leaves the pane.

Keep VoiceOver checks in XCUITest. Do not move those checks to unit tests only.

Hosted unit tests to add or change:

- Narrow host whose pane width is under `320pt` (the existing `210pt` banner host is the right scale). Assert `20pt` insets, header ink inside the left pane, and no header ink in the gutter.
- Wide host `951×669` still expects spanning header, `24pt` / `16pt`, and the regular pill. Existing `todaySideBySideProbeMarginsAre24OutsideAnd16AtTheGutter` stays valid at that size.
- AX narrow: N > 0 has no `today-rollover-count`. N = 0 has the Goals-pane `Rollover` button.
- Banner at `210pt`: glyph, then text, then `Review` below. Text width uses the inset content width.
- Quick-Add field width equals the card content width in a narrow pane. Placeholder is not `+ A` or `A/dd`.
- Goal row with a long title in a narrow regular pane: title width is near the content width, not one word wide. Domain pill sits below the title when the one-line candidate does not fit.
- Calendar event with a long title: time frame is above the title frame. Title height is at most two lines. Block height is at least the stacked content height. Accessibility label still contains the full title.
- Summary-row dots still sit on the first line after the nit (`testAccessibilitySummaryRowsStackLabelThenCount` and the hosted review tests).

Assert observable frames, labels, and presence. Do not assert private helper names.

## Production churn estimate

Hand-written production lines, additions + deletions. Tests, docs, `project.pbxproj`, and `ci.yml` excluded.

| File | Add | Delete | Churn |
| --- | --- | --- | --- |
| `TodaySpreadView.swift` | 78 | 28 | 106 |
| `TodayRolloverViews.swift` | 36 | 22 | 58 |
| `TodayGoalsTasksPane.swift` | 62 | 18 | 80 |
| `TodayCalendarTimelinePane.swift` | 22 | 8 | 30 |
| `TodayRolloverReviewSheet.swift` | 8 | 4 | 12 |
| `DisplayPosture.swift` | 14 | 2 | 16 |
| `TwoPageSpreadShell.swift` | 8 | 2 | 10 |
| **Total** | **228** | **84** | **312** |

312 is under 380. Prefer one build PR. Use the A/B split only if the measured production diff exceeds 380.

`TwoPageSpreadShell` changes only if a narrow layout still passes a header into the shell. Prefer omitting the header at the `TodaySpreadView` call site so the shell stays unchanged. The 10-line shell row is reserve.

## Verification

This plan PR:

- `make ci` on Linux (core tests and purity). Paste the output in the PR.

Build PR (MacBook gate):

- Compile `DuoPlannerApp`. Cloud agents cannot do this.
- Run `TodayHeaderTests`, `TodayRolloverTests`, `TodayGoalsTasksTests`, `TodayCalendarTimelineTests`, `TodayRolloverReviewTests`, and `TodayRolloverUITests` on the iPhone Duo simulator.
- Confirm AX XL and regular narrow two-pane screenshots: `Today` is intact in the left pane, banner has no hyphen, Quick-Add placeholder is readable, goal titles use full width, calendar time sits above the title.

## Constraints checklist

- Light mode only
- No `minimumScaleFactor`
- `DuoPlannerCore` imports only Foundation and Observation
- Never edit `DuoPlannerSchemaV1`, `DuoPlannerSchemaV2.swift`, or the top-level `GoalRecord.swift`
- No third-party packages
- No direct push to `main`
