# Today Build 6a2 plan. Rollover Review sheet UI

Approved. This PR builds 6a2a. 6a2b comes later as its own PR.

**Interim: side-by-side layouts show the one-column sheet until 6a2b; D7 is not signed off until 6a2b merges.**

Base is `main` at `3a771507d725719e68982d9a8bca154f3ec16f44` (Today Build 6a1, GitHub PR #31). That commit already includes `SpreadSession.applyReview`, `RolloverReviewResolver`, `RolloverService.applyReview`, and UX Rev 2.4.

In-flight check, 2026-12-29:

- Open PRs: only #32, Today Build 6b (banner glyph and calendar scrollbar), branch `feat/v2-today-calendar-scrollbar-glyph`.
- No remote branch named `feat/v2-today-rollover-sheet` existed before this plan branch.
- `feat/v2-today-rollover-review` is the merged 6a1 branch.
- `docs/plans/today-build-6.md` is the parent 6a/6b/6a2 split. 6a2 itself is not merged.

Locked sources:

- `docs/ux/duo-planner-v2.md` Rev 2.4, especially §4.6, D7, D14, D15, and §5.1
- SAD Rev 2.2 §3, §5 Flow 4, §6, §9 (Build 6a2 estimate ~225)
- `docs/plans/today-build-6.md`
- `AGENTS.md` and `.cursor/rules/duo-planner.mdc`

`.cursor/skills` is not in this repo.

Repo facts that change 6a2 scope, at `3a77150`:

- 6a1 already shipped the resolver, `applyReview`, and session reload. 6a2 does not re-implement those.
- `PlannerRouter.present(.rolloverReview)` and `dismissSheet()` already exist. A second present while a sheet is up is ignored.
- The pill is still interim static text, hidden at N = 0. The banner is still static text with no `Review` button.
- `RootShellView` does not present `.sheet` yet.
- `-uiTesting -seedRolloverReview` already seeds two pending Day goals titled `UI Rolled 0` and `UI Rolled 1`.
- `UIUserInterfaceStyle` is already `Light`.
- 6a1 deleted `lastRolloverCheckAt`. SAD Flow 4 still requires an in-memory last-checked time, set only when a rollover run finishes without error, never stored.
- `SpreadSession.load` still swallows rollover failure with `try?`. SAD Flow 4 says a failed run shows the error and the next trigger retries.

Choice button labels stay the Rev 2.2 / Flow 4 strings: `Keep Today`, `Tomorrow`, `Cancel Goal`. Summary row labels are `Keeping for Today`, `Moving to Tomorrow`, `Marking Cancelled`.

## What changes

Today still shows the Build 5 interim pill and banner. Neither control opens anything. 6a2 adds the native Rollover Review sheet, opens it from the pill and from the banner `Review` button, and applies held choices through `session.applyReview` once.

The sheet layout follows posture:

- D14 compact / one pane: `.sheet` plus `.presentationDetents([.large])`, one scrolling column.
- D15 horizontal fold: one column in the lower pane, Today dimmed above. Nothing crosses the horizontal gutter.
- D7 side-by-side, including inner portrait and a vertical fold: two columns around the vertical gutter.

6a2 does not add the 6b banner glyph or hide the calendar scrollbar. If #32 is still open, 6a2 edits `TodayRolloverViews.swift`, `RootShellView.swift`, `TodaySpreadView.swift`, `TodayOnePaneView.swift`, `TodayRolloverTests.swift`, and `TodayRolloverUITests.swift` only as needed for the open path. It does not edit `TodayCalendarTimelinePane.swift`.

## Landing order

One build PR after this plan PR, unless the production estimate exceeds the 380 hard cap. The estimate below does exceed that cap, so the split is the landing order.

| Id | Lands | Depends on | Production files it may touch |
| --- | --- | --- | --- |
| 6a2 plan | This draft PR | `main` at `3a77150` | `docs/plans/today-build-6a2.md` only |
| 6a2a | First build slice | 6a1 on `main` | Sheet, D14 one-column, pill and banner open path, apply / cancel / Keep All Today, empty state, last-checked, VoiceOver copy. Horizontal fold uses the one-column sheet. |
| 6a2b | Second build slice | 6a2a | D7 two-column sheet, D15 lower-pane placement with Today dimmed above. |
| 6b | Separate, already in flight as #32 | `main` | Banner glyph and calendar scrollbar. Independent of 6a2. |

```
main 3a77150
  -> 6a2 plan (this PR)
    -> 6a2a sheet, D14, pill and banner open D7
      -> 6a2b D7 two columns and D15 lower pane
main 3a77150
  -> 6b glyph and scrollbar, PR #32
```

6a2a must not merge as the finished D7 lock. Side-by-side Today would still show a one-column sheet. Either keep 6a2a unmerged until 6a2b lands, or treat 6a2a as a stacked draft. 6b does not wait for 6a2.

If the 6a2a build stays at or under 380 and can also fit D7 and D15 without crossing the cap, ship one 6a2 PR and skip the split.

## Data shape

Hold sheet draft in one value. Reuse 6a1 types. Do not add a second pending count.

```swift
struct RolloverReviewDraft: Equatable {
    var pending: [Goal]
    var ownChoices: [UUID: RolloverChoice]
    var resolved: [UUID: RolloverChoice]
}

enum RolloverReviewLayout: Equatable {
    case compactColumn
    case stackedLowerPane
    case sideBySideColumns
}

struct RolloverReviewCounts: Equatable {
    var keepToday: Int
    var tomorrow: Int
    var cancel: Int
}
```

`RolloverReviewResolver.resolvedChoices(pending:ownChoices:)` already returns the live choice of every listed goal. Counts are those resolved values, not `ownChoices` alone. Untouched goals start on Keep Today, so the D7 sample `1 / 2 / 0` is three resolved counts.

`RolloverReviewLayout` is derived from `DisplayPosture`:

- `.folded` → `compactColumn` (D14)
- `.unfolded` with `.stacked` → `stackedLowerPane` (D15)
- `.unfolded` with `.sideBySide` → `sideBySideColumns` (D7), including inner portrait and a vertical fold

`SpreadSession` gains `lastRolloverCheckedAt: Date?`. Set it only when `runRollover` returns without throwing, including a run that moves nothing. Leave it unchanged on failure. Never persist it.

`DuoPlannerCore` stays Foundation and Observation only. Sheet views stay in the app target.

## Approach

### Open path

1. The pill is always shown once the sheet exists. N > 0: `Rollover (N)`, fill `#FEF3C7`, border `#FDE68A`, text `ink.primary`. N = 0: `Rollover`, fill `bg.secondary`, text `ink.secondary`. Hit area `44×44pt`.
2. Two-pane banner stays hidden at N = 0. When N > 0 it keeps the amber chrome and adds trailing `Review`. One pane still has no banner.
3. Pill tap or `Review` calls `router.present(.rolloverReview)`.
4. `RootShellView` presents one `.sheet` while `presentedSheet == .rolloverReview`. No stacked modal.
5. Fold or unfold does not clear `presentedSheet` or the sheet draft. Router state lives above posture.

30-04 lands here. Banner visibility stays one helper, `pendingReviewCount > 0` and not one pane. The pill no longer uses that helper.

Until #32 merges, add `Review` to the current banner on `main`. After #32, keep the leading glyph and put `Review` on the trailing edge inside the 16pt padding. Do not add the glyph in 6a2.

### Sheet behaviour

- List is `RolloverPlanner.pendingReview`. Tomorrow goals are not listed the next morning unless they go unfinished past that day.
- Choices stay in the sheet until Apply. Top `Done` equals Apply. Top `Cancel` discards. Swipe-to-close equals Cancel, with no confirm prompt.
- Apply, `Done`, and `Apply Rollover Decisions (N)` call `session.applyReview` once with the current `ownChoices`. The service re-resolves, re-reads pending, and saves once. Then `session.load` recomputes N. The sheet dismisses. When N is 0 the banner hides. The pill stays, in the N = 0 style.
- `Keep All Today` overrides choices already made. It is `applyReview` with every pending ID set to Keep Today, then close.
- Cancel discards `ownChoices`. Goals stay on today and stay unreviewed. N does not change.
- Empty state, from the quiet `Rollover` pill: toolbar title `Rollover Review` and trailing `Done` only. No top `Cancel`. Body `Nothing to review`, then `Run Manual Rollover Check`. Hide `Keep All Today`, the summary, the cancelled note, and Apply. `Done` closes. One column in every posture.
- `Run Manual Rollover Check` calls `runRollover`, then `session.load`. Newly found goals join the list. Choices already made stay. Subtitle `Last checked: Today at <time>` uses `lastRolloverCheckedAt`.
- Apply failure keeps the sheet open and shows `Couldn't apply rollover choices.`
- Light mode only. Tokens from §2.1. No dark palette.

Sub-goal rules are already locked and already implemented in `RolloverReviewResolver`. The sheet displays them:

- Listed sub-goal sits directly under its parent, indented 16pt, one step only.
- Context line `Sub-goal of <parent title>` with `arrow.turn.down.right`. If the parent is not listed, no indent, usual ancestor path, start on Keep Today.
- Caption under the three buttons, `.footnote`, `ink.secondary`: `Following parent goal`, `Your choice`, or `Not cancelled with its parent`.
- Selected choice: `accent.primary` fill, white text, leading `checkmark`, selected trait. Unselected: `bg.card`, hairline, `ink.primary`.
- Three 44pt choices. Default text sizes keep one row, each label on one line. Accessibility sizes stack the three buttons vertically, full width. No truncated or shrunk text.

### Chrome Rev 2.4 locks

- Native `.sheet`. Title `Rollover Review`, centred, semibold, `ink.primary`.
- Leading toolbar `Cancel`: plain text, `accent.primary`, not filled.
- Trailing toolbar `Done`: plain text, `accent.primary`, semibold, not filled.
- Header card, `bg.secondary`, 14pt continuous corners, 16pt padding: leading `clock.arrow.circlepath` in `ink.secondary`; title `N Unfinished Day Goals` / `1 Unfinished Day Goal`; subtitle `Auto-rolled to Today on day open · Manual rollover ready anytime`.
- `Keep All Today`: fill `accent.tint`, text `accent.primary`, `.subheadline.weight(.semibold)`, 12pt radius, min height 44pt. Two-column: trailing edge of the header card. D14: own full-width row under the subtitle if it does not fit beside the title. D15: trailing, beside the title.
- Section labels `.caption.weight(.semibold)`, uppercase, `ink.secondary`: `UNFINISHED PAST-DUE GOALS` with trailing `N items` / `1 item`; `ROLLOVER SUMMARY` with trailing `Rollup Impact`.
- Summary rows: label leading, count trailing, hairline between rows. Count copy `1 goal` when the count is 1, otherwise `N goals`, including `0 goals`. Dots: `accent.primary`, `ink.primary`, `ink.tertiary`.
- Cancelled note, `.subheadline`, `ink.secondary`, leading leaf hidden from VoiceOver: `Cancelled goals stay in your history but are excluded from active progress rollups — dropping what no longer matters never penalizes your parent goals.`
- Manual-check row: leading sync symbol, title `.body.weight(.semibold)` `ink.primary`, subtitle `.footnote` `ink.secondary`, trailing `chevron.right` in `ink.tertiary`. Min height 44pt.
- Bottom primary: `Apply Rollover Decisions (N)`, fill `accent.primary`, white text, semibold, 12pt radius, min height 44pt. N is the listed-goal count. The button scrolls with the content.
- Margins: 20pt horizontal in the single column; 24pt outer horizontal on the two-column sheet; 16pt between each column and the vertical gutter. Cards 16pt padding, 12pt gap between sibling cards. Toolbar stays pinned.

D14 column order: header card with `Keep All Today`, `UNFINISHED PAST-DUE GOALS`, goal cards, `ROLLOVER SUMMARY`, summary card, cancelled note, `Run Manual Rollover Check`, `Apply Rollover Decisions (N)`.

D7 columns: left is the header card and the goal list; right is the summary, the cancelled note, `Run Manual Rollover Check`, and Apply. Nothing crosses the gutter.

D15: same single column and order as D14, in the lower pane, Today dimmed above. If the system moves the sheet onto one side of the fold, the single column fills that sheet. Margins 20pt.

### VoiceOver

Pill is a button.

- N = 0: label `Rollover`, hint `Opens Rollover Review.`
- N = 1: label `Rollover (1)`, hint `1 unfinished goal rolled over. Opens Rollover Review.`
- N > 1: label `Rollover (N)`, hint `N unfinished goals rolled over. Opens Rollover Review.`

Banner text stays `N unfinished goals rolled over` / `1 unfinished goal rolled over`. `Review` label `Review`, hint `Opens Rollover Review.`

Sheet: focus stays on the tapped choice and reads selected first. Then one announcement for untouched sub-goals at every level, using the locked singular and plural strings in §4.6. No announcement when there are no untouched sub-goals. A sub-goal card label includes `sub-goal of <parent title>` and the caption.

Hosted tests on iOS 27.3 cannot walk the SwiftUI accessibility tree. VoiceOver labels, hints, traits, and announcements are XCUITests in `DuoPlannerAppUITests`, launched with `-uiTesting -seedRolloverReview`. Hosted tests cover state, counts, copy helpers, frames, and presentation.

## Named differences from the Stitch frames

Rev 2.4 §1: this document wins where it names a difference from a frame.

| Frame | Named difference | Build |
| --- | --- | --- |
| D7 | `Done` is drawn as a filled `#1D4ED8` rounded rectangle | Native toolbar text button, `accent.primary`, semibold, not filled |
| D15 | Frame is drawn at a narrow portrait width, not inner-portrait width | Inner-portrait horizontal fold, single column in the lower pane |
| D15 | Summary rows omit the leading dots | D7 dots |
| D15 | Manual-check row draws the title in `accent.primary` with a trailing refresh symbol | D7 row: leading sync symbol, title `ink.primary`, trailing `chevron.right` |
| D15 | Sub-goal context line omits `arrow.turn.down.right` | D7 context-line symbol |
| D1, D13 | Drawn `Review` button edge is a cooler grey than `#E6E1D8` | Hairline token `border.hairline` |

## Files 6a2 touches

Production, counted against the cap:

- `Apps/DuoPlannerApp/DuoPlannerApp/TodayRolloverReviewSheet.swift` (new)
- `Apps/DuoPlannerApp/DuoPlannerApp/TodayRolloverViews.swift`
- `Apps/DuoPlannerApp/DuoPlannerApp/RootShellView.swift`
- `Apps/DuoPlannerApp/DuoPlannerApp/TodaySpreadView.swift`
- `Apps/DuoPlannerApp/DuoPlannerApp/TodayOnePaneView.swift`
- `Apps/DuoPlannerApp/DuoPlannerApp/TodayGoalsTasksPane.swift`
- `Apps/DuoPlannerApp/DuoPlannerApp/DuoPlannerApp.swift` (extend `-seedRolloverReview` with a listed parent and sub-goal)
- `Packages/DuoPlannerCore/Sources/DuoPlannerCore/SpreadSession.swift` (in-memory last-checked; surface rollover failure)

Tests, excluded from the cap:

- `Apps/DuoPlannerApp/DuoPlannerAppTests/TodayRolloverReviewTests.swift` (new)
- `Apps/DuoPlannerApp/DuoPlannerAppTests/TodayRolloverTests.swift`
- `Apps/DuoPlannerApp/DuoPlannerAppUITests/TodayRolloverUITests.swift`
- `Packages/DuoPlannerCore/Tests/DuoPlannerCoreTests/SpreadSessionRolloverTests.swift`
- `Apps/DuoPlannerApp/DuoPlannerApp.xcodeproj/project.pbxproj`

Out of 6a2: `DuoPlannerSchemaV1`, `DuoPlannerSchemaV2.swift`, top-level V1 `GoalRecord.swift`, `GoalCascade.periodFits`, `TodayCalendarTimelinePane.swift`, banner glyph, Core resolver rewrite.

If the split lands, 6a2a may touch every production file above except the D7/D15 layout branches. 6a2b then edits the sheet and `RootShellView` presentation for two columns and the lower pane.

## Production churn estimate

Hand-written production additions plus deletions. Tests, docs, `project.pbxproj`, and `ci.yml` excluded. Target ~300. Hard cap 380.

| File | Est. |
| --- | ---: |
| `TodayRolloverReviewSheet.swift` | 248 |
| `TodayRolloverViews.swift` | 78 |
| `RootShellView.swift` | 28 |
| `TodaySpreadView.swift` | 16 |
| `TodayOnePaneView.swift` | 6 |
| `TodayGoalsTasksPane.swift` | 10 |
| `DuoPlannerApp.swift` | 18 |
| `SpreadSession.swift` | 26 |
| **6a2 one-PR estimate** | **430** |

430 is over the 380 hard cap. SAD §9 still lists ~225 because that number predates Rev 2.4 chrome, D14, D15, last-checked, and the pill/banner rewrite.

### Split if the cap holds

| Slice | Files | Est. |
| --- | --- | ---: |
| 6a2a | Sheet one-column content, D14 detents, pill, banner `Review`, `RootShellView` sheet, last-checked, seed | 318 |
| 6a2b | D7 two columns around the gutter, D15 lower pane and dimmed Today | 112 |
| **Split total** | | **430** |

6a2a is near the ~300 target and under 380. 6a2b is under the target. Do not raise the cap.

## Tests

### Hosted unit tests

State and counts, no accessibility-tree walk:

- `reviewDraftStartsEveryListedGoalOnKeepToday`
- `summaryCountsFollowResolvedChoicesNotOwnChoicesAlone`
- `summaryCountCopyUsesSingularAndPluralIncludingZeroGoals`
- `headerTitleUsesSingularAndPluralUnfinishedDayGoals`
- `sectionItemCountUsesSingularAndPlural`
- `keepAllTodaySetsEveryPendingIDToKeepToday`
- `applyDoneAndBottomButtonShareOneApplyReviewCall`
- `cancelAndSwipeDiscardOwnChoicesAndLeavePendingCount`
- `emptyStateHidesKeepAllSummaryCancelNoteAndApply`
- `manualCheckAddsNewGoalsAndKeepsOwnChoices`
- `lastCheckedUpdatesOnlyAfterSuccessfulRollover`
- `failedRolloverLeavesLastCheckedAndSetsError`
- `applyReviewFailureKeepsSheetOpenAndSetsApplyError`
- `pendingReviewCountDropsAfterApplyReview`
- `pillAlwaysVisibleIncludingZero`
- `quietPillUsesSecondaryFillAndInk`
- `pendingPillUsesAmberFillBorderAndPrimaryInk`
- `bannerReviewUsesLockedCopyAndHairline`
- `pillAndReviewMeetFortyFourPointHitArea`
- `compactSheetUsesLargeDetentAndOneColumn`
- `choiceButtonsMeetFortyFourPointHitArea`
- `accessibilitySizeStacksTheThreeChoices`
- `listedSubGoalIndentsSixteenPointsOnce`
- `twoPaneSheetColumnsDoNotCrossTheGutter` (6a2b if split)
- `horizontalFoldSheetStaysInTheLowerPane` (6a2b if split)
- `zeroPendingStillShowsQuietPillAndHidesBanner`

Update existing Build 5 tests that expect hide-at-zero and static pill/banner: `zeroPendingHidesHeaderAndBanner`, `markingListedGoalsDoneDropsCountAndHidesChrome`, and the UI tests that assert static text and no `Review` button.

Linux `swift test` covers `SpreadSession` last-checked and apply-review reload. Resolver tests from 6a1 stay green. 6a2 does not rewrite them.

### XCUITests in `DuoPlannerAppUITests`

Launch `-uiTesting -seedRolloverReview`. Add `-postureControls` when the case needs two panes or a fold.

- `testPillIsButtonWithRev24LabelAndHintWhenPending`
- `testQuietPillIsButtonWithRolloverLabelAndHint`
- `testBannerReviewButtonLabelAndHint`
- `testPillOpensRolloverReviewSheet`
- `testBannerReviewOpensRolloverReviewSheet`
- `testSheetCancelLeavesSeededGoalsUnreviewed`
- `testKeepAllTodayClearsPendingAndShowsQuietPill`
- `testApplyTomorrowRemovesGoalFromToday`
- `testEmptyStateShowsNothingToReviewAndManualCheck`
- `testChoiceVoiceOverReadsSelectedTrait`
- `testSubGoalFollowAnnouncementsMatchUXCopy` (needs the parent/sub-goal seed)
- `testCompactSheetShowsOneColumn`
- `testTwoPaneSheetShowsTwoColumns` (6a2b if split)
- `testHorizontalFoldSheetSitsInLowerPane` (6a2b if split)

Existing `testTwoPaneRolloverVoiceOverIsStaticSummary` and `testAccessibilitySideBySideHasOneCountInRightPane` must change: the pill is a button, and two-pane VoiceOver reads the banner summary plus the `Review` button.

## Verification

- [ ] `make ci` passes.
- [ ] macOS hosted tests named above pass.
- [ ] XCUITests named above pass on the Mac gate.
- [ ] Live: seed pending goals, open the sheet from the pill, set one Tomorrow, Apply, confirm N drops and the Tomorrow goal is gone from Today.
- [ ] Live: parent Tomorrow, listed child Keep Today, both still linked, both still markable Done.
- [ ] Live: D14 large sheet, D7 two columns, D15 lower pane, accessibility text size stacks the three choices.
- [ ] Operator review of D7 / D14 / D15 before merge. This PR changes an interaction.

This plan run writes no Swift, so it does not run the Mac app tests.

## Rulings (approved 2026-12-29)

These close the open questions. They are locked for 6a2a and 6a2b.

1. If `lastRolloverCheckedAt` is nil, hide the last-checked subtitle.
2. `<time>` uses locale short time.
3. Manual-check glyph is `arrow.triangle.2.circlepath` in `#1D4ED8`. Cancelled-note glyph is `leaf` in `#15803D`. Both are `.body` size and `accessibilityHidden(true)`.
4. `.presentationDetents([.large])` on every sheet.
5. D15 uses a native `.sheet`, never a custom lower-pane presentation. The system places sheets around the fold. 6a2a therefore uses that same native one-column sheet on the horizontal fold. 6a2b does not add a custom lower-pane overlay.
6. Goal cards are identical on D14, D15, and D7. No progress bar.
   - Meta line: `From <Day, Mon d>` · status symbol and status name in `.caption` `ink.secondary`, with the domain pill trailing.
   - Title: `.body.weight(.semibold)`.
   - Context line: top-level goals show the ancestor path with the leading hierarchy glyph. Sub-goals show `arrow.turn.down.right` + `Sub-goal of <parent>`.
   - Then the three-choice row, and the caption `Following parent goal` when it applies.
   - Listed sub-goals indent 16pt.
7. Section labels appear on D7 too. That belongs to 6a2b.
8. Errors show inline from `session.lastErrorMessage`, with no second alert.
9. #32 merges first. If it lands during 6a2a, rebase. Do not add the glyph or touch `TodayCalendarTimelinePane.swift`.

6a2a ships the one-column sheet in every posture, including side-by-side. That is interim. D7 two-column layout is 6a2b.

Retired by Rev 2.4, not open: Pending Bill split-day gate; missing sheet title, Cancel / Done / Keep All Today / Apply placement; summary labels; cancelled-note copy; Review button title; quiet-pill VoiceOver at N = 0; D14 and D15 layouts.

## Out of scope

- Build 6b glyph and calendar scrollbar
- Build 7, removal of the `.folded` swipe branch
- Goals tab, Tasks tab, Vision
- Schema edits
- `periodFits` changes
- Dark mode
- Third-party packages
- Task rollover
