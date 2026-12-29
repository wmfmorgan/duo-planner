# Today Build 6 plan. Rollover Review sheet

Approved. This PR builds 6a1, the non-UI core. 6a2 builds the sheet UI next. 6b, the banner glyph and calendar scrollbar, is a separate PR off `main`.

Base is `main` at `399e5db9912a18a17ad6aa02edefb1e828addc05` (Today Build 5, GitHub PR #30). Open PRs on that repo were empty when this plan was written. No remote branch named `feat/v2-today-rollover-review` existed. Build 6 is not merged.

Locked sources used here:

- `docs/ux/duo-planner-v2.md` UX Rev 2.3, especially D7 and §4.6
- SAD Rev 2.2 §4, §5 Flow 4, §6, §9 (Build 6 is the Rollover Review sheet, estimate ~300)
- PRD v2.0 §4 rollover
- Decisions, 2026-12-23 Rollover Review defaults and Jared's follow-up

This plan does not invent D7 chrome that those sources leave blank. Those blanks are open questions.

## What changes

Today still shows the Build 5 interim `Rollover (N)` text and the two-pane amber banner. Neither control opens anything. Build 6 adds the D7 sheet, applies per-goal choices, restyles the pill and banner so they open that sheet, puts the Mugatu banner glyph in place, and hides the Today calendar scrollbar.

A parent and a Day sub-goal may land on different days after Apply and must stay linked and editable. ADR-13's save-check already shipped. `periodFits` stays unchanged.

## Landing order

Three slices. Combined production churn is over the ~300 target, so this is the split.

| Id | Lands | Depends on | Production files it may touch |
| --- | --- | --- | --- |
| 6a1 | First | `main` at `399e5db` or later | `DuoPlannerCore` review resolver, `applyReview`, `SpreadSession` reload, nit 30-02. No SwiftUI. Tests excluded from the cap. |
| 6a2 | Second | 6a1 | Sheet UI, pill and banner open path, `RootShellView` presentation. No 6b files. |
| 6b | Separate PR off `main` | `main` | Banner glyph and calendar scrollbar only. Already in flight. This branch does not touch those files. |

6a1 is core. 6a2 is the sheet UI. 6b is the banner glyph and the calendar scrollbar. Split parent and sub-goal days ride with 6a1, because Apply can put them on different days. ADR-13 does not get its own PR. The `periodFits` relaxation named in the kickoff is not the locked ADR-13 rule, and the save-check that is ADR-13 is already on `main`.

```
main 399e5db
  -> 6a1 core applyReview, resolver, SpreadSession reload
    -> 6a2 sheet UI, pill and banner open D7
main 399e5db
  -> 6b glyph and calendar scrollbar, separate PR
```

6a2 depends on 6a1. 6b does not wait for 6a1 or 6a2.

## Already on main

These facts change the Build 6 scope. They are repo facts at `399e5db`.

- `PlannerRouter.present(.rolloverReview)` and `dismissSheet()` already exist. A second present while a sheet is up is ignored.
- `RolloverPlanner.pendingReview(in:today:)` already returns open Day goals on today with `rolloverReviewDay == today`.
- `SpreadSession.pendingReviewCount` already tracks that list. Marking a listed goal Done or Cancelled already drops N.
- `RolloverService.apply(_:to:today:)` already applies one `RolloverChoice`. For Keep Today and Tomorrow it calls `RolloverPlanner.moves`, which also moves Day descendants that still share the goal's current day.
- `GoalCascade.validateSave` already skips the period check unless the goal is new or `parentID` or `periodKey` changed. `parentCandidates` already keeps the current parent. `SwiftDataRolloverStore.applyPeriodMoves` writes without `GoalCascade.validate`.
- Tests already cover split-day saves: `validateSaveAllowsDoneAfterRolloverParentChildSplit`, `validateSaveAllowsDoneWhenParentMovesAheadOfChild`, `testRolledApartParentChildCanStillBeMarkedDone`.
- Folded Goals and Tasks already hide the vertical indicator with `.scrollIndicators(.hidden)`. PR #27 pinned that with `showsVerticalScrollIndicator`. The calendar timeline still uses the system indicator.

## ADR-13 and split days

SAD Rev 2.2 locked this sentence from Bill on 2026-12-27: a goal and its sub-goal can be on different days after a rollover review and stay linked.

SAD Rev 2.2 ADR-13 is the save check, not a `periodFits` relaxation:

- Structural checks always run.
- The period check runs on the goal only if it is new, or `parentID` or `periodKey` changed.
- The period check runs on direct children only if the goal's own `periodKey` changed.
- `applyPeriodMoves` skips period checks.
- `periodFits` and its `rolledOverFromPeriodKey` fallback stay unchanged.
- `parentCandidates` stays strict, and always includes the current parent.

That save check is already on `main` from PR #22 and later SAD Rev 2.2 work. Build 6 must not edit `periodFits`. Build 6 must not edit `DuoPlannerSchemaV1`, `DuoPlannerSchemaV2.swift`, or the top-level V1 `GoalRecord.swift`. `DuoPlannerCore` stays Foundation and Observation only.

What Build 6 still has to do for split days is stop review Apply from moving a listed sub-goal with its parent. `RolloverPlanner.moves(for:goal:today:in:)` still moves Day descendants that share the current day. D7 and SAD Flow 4 say a sub-goal's own resolved choice wins, Cancel Goal on a parent does not spread, and Apply computes every listed goal then saves once, parents first.

Automatic `RolloverPlanner.plan` still moves Day descendants that share the old day. That is rollover-on-open, not review Apply.

## 6a1. Core applyReview

Non-UI. `DuoPlannerCore` plus `SpreadSession` reload. Estimate about 142 production lines.

Gilfoyle rulings, binding:

- Review Apply never calls `RolloverPlanner.moves`.
- `applyReview(_:today:)` rewrites each still-pending listed goal with `RolloverPlanner.apply(_:to:today:)` and saves once through `applyPeriodMoves`, parents first.
- A sub-goal's own resolved choice wins. Cancel Goal on a parent does not spread.
- Re-read the pending list at Apply time. Skip IDs that are finished, deleted, or moved off today, without an error.
- Keep All Today is `applyReview` with every pending ID set to Keep Today.
- Keep `apply(_:to:today:)` for existing tests.
- Automatic `plan` still moves same-day Day descendants.
- ADR-13: no `periodFits` change. Add the review-apply path to the split-day save tests.
- Nit 30-02: delete `lastRolloverCheckAt` if nothing on `main` reads it outside tests. Best-effort rollover on load stays non-fatal.
- Unlisted Done, Cancelled, or never-rolled-over sub-goals stay on today and stay linked.

## 6a2. Sheet and choices

### Depends on

- [ ] `main` includes Build 5 (`399e5db` or later).
- [ ] Mugatu answers the D7 chrome questions in the open-questions section, or the build run is told to follow D7 frame `97c0692078a449048441c915074f5758` only where this plan already quotes a locked string.
- [ ] Gilfoyle confirms that review Apply uses one choice per listed goal and does not call `RolloverPlanner.moves`.

### Data shape

Hold sheet state in one value. Do not scatter booleans across views.

```swift
public struct RolloverReviewItem: Equatable, Sendable, Identifiable {
    public var goal: Goal
    public var displayedChoice: RolloverChoice
    public var hasOwnChoice: Bool
    public var caption: String?
    public var contextLine: String
    public var indent: Bool
}

public struct RolloverReviewDraft: Equatable, Sendable {
    public var items: [RolloverReviewItem]
    public var ownChoices: [UUID: RolloverChoice]
}

public enum RolloverReviewResolver {
    public static func draft(
        pending: [Goal],
        catalog: [Goal],
        ownChoices: [UUID: RolloverChoice]
    ) -> RolloverReviewDraft

    public static func resolvedChoices(
        pending: [Goal],
        catalog: [Goal],
        ownChoices: [UUID: RolloverChoice]
    ) -> [UUID: RolloverChoice]

    public static func announcement(
        tapped: Goal,
        choice: RolloverChoice,
        draftBefore: RolloverReviewDraft,
        draftAfter: RolloverReviewDraft
    ) -> String?
}

public protocol RolloverService {
    func runRollover(today: PeriodKey) async throws -> [Goal]
    func apply(_ choice: RolloverChoice, to goalID: UUID, today: PeriodKey) async throws
    func applyReview(_ choices: [UUID: RolloverChoice], today: PeriodKey) async throws
}
```

`RolloverReviewResolver` lives in `DuoPlannerCore`. It imports Foundation only.

Resolution rules, all locked:

- Every listed goal starts on Keep Today.
- A listed sub-goal follows its direct parent between Keep Today and Tomorrow until the user taps any choice on that sub-goal, including the choice already showing.
- Following walks down through untouched sub-goals and stops at a sub-goal with its own choice.
- Cancel Goal on a parent does not spread. An untouched sub-goal shows Keep Today. If the parent later returns to Keep Today or Tomorrow, that untouched sub-goal follows again.
- If the parent is not on the list, the sub-goal has no indent, shows the usual path, and starts on Keep Today.
- Apply uses the resolved choice of every listed goal. Parents resolve before sub-goals. The store saves once.

`applyReview` must not call `RolloverPlanner.moves`. Each listed goal is rewritten with `RolloverPlanner.apply(_:to:today:)`, which already clears `rolloverReviewDay` and leaves `rolledOverFromPeriodKey` alone. Unlisted descendants stay where they are. SAD Flow 4 says only deleting affects the whole branch.

Keep `apply(_:to:today:)` for existing tests. The sheet calls `applyReview` only.

### State flow

`PlannerRouter` owns presentation. `SpreadSession` owns N and the pending list. The sheet owns draft choices until Apply, Done, Keep All Today, Cancel, or swipe-to-close.

1. `TodayRolloverCountLabel` or the banner `Review` button calls `router.present(.rolloverReview)`.
2. `RootShellView` presents one `.sheet` when `router.presentedSheet == .rolloverReview`. It does not stack another modal.
3. The sheet reads `session.catalog` and `RolloverPlanner.pendingReview`. It builds a `RolloverReviewDraft` with empty `ownChoices`.
4. Taps update `ownChoices` and recompute the draft. Nothing is written to the store yet.
5. Apply, top Done, or Keep All Today calls `session.applyReview(...)`, which calls `rollover.applyReview`, then `session.load(period:)`. Load recomputes `pendingReviewCount` from the catalog. The sheet dismisses. When N is 0 the banner hides. The pill stays, in the N = 0 style.
6. Top Cancel or swipe-to-close discards `ownChoices`. Goals stay on today and stay unreviewed. N does not change.
7. `Run Manual Rollover Check` calls `runRollover`, then `session.load`. Newly found goals join the list. Choices already made stay.
8. Fold or unfold does not clear `presentedSheet` or `ownChoices`. Router state lives above posture.

N updates live because `SpreadSession` is `@Observable` and `pendingReviewCount` is recomputed on every successful `load`. After Apply, load is the only N write. The sheet does not keep a second count.

Once the sheet exists, the pill is always shown. Build 5 hid it at N = 0. UX Rev 2.3 §4.6 replaces that interim rule.

### Files 6a2 touches

Production:

- `Packages/DuoPlannerCore/Sources/DuoPlannerCore/RolloverReviewResolver.swift` (new)
- `Packages/DuoPlannerCore/Sources/DuoPlannerCore/Repositories.swift`
- `Packages/DuoPlannerCore/Sources/DuoPlannerCore/RolloverService.swift`
- `Packages/DuoPlannerCore/Sources/DuoPlannerCore/SpreadSession.swift`
- `Apps/DuoPlannerApp/DuoPlannerApp/TodayRolloverReviewSheet.swift` (new)
- `Apps/DuoPlannerApp/DuoPlannerApp/TodayRolloverViews.swift`
- `Apps/DuoPlannerApp/DuoPlannerApp/RootShellView.swift`
- `Apps/DuoPlannerApp/DuoPlannerApp/TodaySpreadView.swift`
- `Apps/DuoPlannerApp/DuoPlannerApp/TodayOnePaneView.swift`
- `Apps/DuoPlannerApp/DuoPlannerApp/TodayGoalsTasksPane.swift`

Tests, excluded from the cap:

- `Packages/DuoPlannerCore/Tests/DuoPlannerCoreTests/RolloverReviewResolverTests.swift` (new)
- `Packages/DuoPlannerCore/Tests/DuoPlannerCoreTests/RolloverServiceTests.swift`
- `Packages/DuoPlannerCore/Tests/DuoPlannerCoreTests/SpreadSessionRolloverTests.swift`
- `Apps/DuoPlannerApp/DuoPlannerAppTests/TodayRolloverTests.swift`
- `Apps/DuoPlannerApp/DuoPlannerAppTests/TodayRolloverReviewTests.swift` (new)
- `Apps/DuoPlannerApp/DuoPlannerAppUITests/TodayRolloverUITests.swift`
- `Apps/DuoPlannerApp/DuoPlannerApp.xcodeproj/project.pbxproj`

Out of 6a2: schema files, `GoalCascade.periodFits`, `TodayCalendarTimelinePane` scrollbar, banner glyph. 30-02 lands in 6a1. 30-04 lands with the pill and banner open path.

### Pill and banner after the sheet exists

UX Rev 2.3 §4.6, once the sheet is built:

- Pill always shown. Hit area `44×44pt`.
- N > 0: `Rollover (N)`, fill `#FEF3C7`, border `#FDE68A`, text `ink.primary`, no blue dot.
- N = 0: `Rollover`, fill `bg.secondary`, text `ink.secondary`. Opens the empty state.
- Banner, two panes only. Same amber. Hidden when N is 0. Copy stays `N unfinished goals rolled over` / `1 unfinished goal rolled over`. Text wraps. The banner's `Review` button opens D7. Hit area `44×44pt`.
- One pane still has no banner. The pill opens D7.
- Interim static text, no button trait, and hide-at-zero all end.

30-04 is in 6a2. `pendingReviewCount > 0` for the banner lives in one helper, for example `TodayRolloverChrome.showsBanner(count:posture:)`. The pill no longer uses that helper, because the pill is always visible.

### D7 behaviour the sheet must implement

Locked by UX §4.6, SAD Flow 4, and Jared's defaults:

- List is `pendingReview`. Tomorrow goals are not listed the next morning unless they go unfinished past that day.
- Choices stay in the sheet until Apply. Top Done equals Apply. Top Cancel discards. Swipe-to-close equals Cancel, with no confirm prompt.
- Keep All Today overrides choices already made, keeps every listed goal on today, marks them reviewed, and closes the sheet.
- Empty state, from the quiet `Rollover` pill: `Nothing to review`, `Run Manual Rollover Check`, and `Done` only. Hide Keep All Today, the summary, Apply, and top Cancel.
- Each listed goal offers three 44pt choices: `Keep Today`, `Tomorrow`, `Cancel Goal`. Each goal starts on Keep Today.
- Cancel Goal carries a calm note that Cancelled is excluded from progress rollups. Exact note copy is an open question if Mugatu has not locked the string.
- Sub-goal card sits directly under its parent, indented `16pt` on the leading side, one step only. Context line `Sub-goal of <parent title>` with `arrow.turn.down.right`, wrapping.
- Caption under the three buttons, `.footnote`, `ink.secondary`, always present on listed sub-goals: `Following parent goal`, `Your choice`, or `Not cancelled with its parent`.
- Selected choice: `accent.primary` fill, white text, leading `checkmark`, selected trait. Unselected: `bg.card` fill, hairline border, `ink.primary` text.
- VoiceOver: focus stays on the tapped button and reads selected first. Then one announcement for untouched sub-goals at every level, using the locked singular and plural strings in §4.6. No announcement when there are no untouched sub-goals. A sub-goal card label includes `sub-goal of <parent title>` and the caption.
- Two-pane sheet splits content into left and right columns around the gutter. Nothing crosses the gutter. SAD §3 says the system may also move the sheet for the fold.
- Accessibility text sizes: no truncated or shrunk D7 text. Exact wrapping rules that §4.6 does not number stay with Mugatu.
- `Run Manual Rollover Check` is inside D7.

D7 frame sample, already named in the UX doc: `Draft v2.0 milestone brief` on Tomorrow, sub-goal `Collect reviewer comments` indented on Tomorrow with `Following parent goal`, `Call bike shop about tune-up` on Keep Today, summary `1 / 2 / 0`.

### 6a2 production churn estimate

Hand-written production additions plus deletions. Tests, docs, and `project.pbxproj` excluded.

| File | Est. |
| --- | ---: |
| `RolloverReviewResolver.swift` | 90 |
| `Repositories.swift` | 2 |
| `RolloverService.swift` | 28 |
| `SpreadSession.swift` | 22 |
| `TodayRolloverReviewSheet.swift` | 175 |
| `TodayRolloverViews.swift` | 48 |
| `RootShellView.swift` | 16 |
| `TodaySpreadView.swift` | 10 |
| `TodayOnePaneView.swift` | 4 |
| `TodayGoalsTasksPane.swift` | 6 |
| **6a2 sheet estimate before the 6a1 split** | **~401** |

6a1 takes the resolver, `applyReview`, and session reload, about 142 lines. 6a2 then holds the sheet, presentation, and pill/banner open path.

### 6a2 tests

Core, Linux `swift test`:

- `reviewDraftStartsEveryListedGoalOnKeepToday`
- `untouchedSubGoalFollowsParentBetweenKeepTodayAndTomorrow`
- `tapOnSubGoalBecomesOwnChoiceEvenIfAlreadySelected`
- `followingStopsAtOwnChoiceAndContinuesThroughUntouchedLevels`
- `cancelOnParentDoesNotSpreadAndUntouchedChildShowsKeepToday`
- `parentReturningToKeepTodayOrTomorrowRestoresFollowing`
- `subGoalWithoutListedParentHasNoIndentAndStartsOnKeepToday`
- `applyReviewWritesResolvedChoicesOnceParentsFirst`
- `applyReviewDoesNotMoveUnlistedDescendants`
- `applyReviewClearsReviewDayAndLeavesOrigin`
- `applyReviewParentTomorrowChildKeepTodayStayLinked`
- `validateSaveStillAllowsEditsAfterReviewSplit` (reuse the existing split-day save tests; add a review-apply path)
- `keepAllTodayOverridesOwnChoices`
- `manualCheckAddsNewGoalsAndKeepsOwnChoices`
- `pendingReviewCountDropsAfterApplyReview`

App hosted tests:

- Pill tap sets `presentedSheet` to `.rolloverReview`.
- Banner Review does the same in two panes.
- One pane has no banner and still opens the sheet from the pill.
- Apply that leaves N = 0 dismisses the sheet and hides the banner. The pill remains as `Rollover`.
- Cancel and swipe leave N unchanged.
- Empty state from N = 0 shows `Nothing to review`.
- Choice buttons measure at least 44pt tall.
- Sub-goal indent is 16pt when the parent is listed.
- Two-pane sheet columns do not cross the gutter frame.
- Accessibility size still shows full titles and captions.

UI tests:

- Pill and banner Review are buttons.
- VoiceOver labels for the three choices, selected trait, and the locked sub-goal announcements.
- Sheet Cancel leaves the seeded goals unreviewed.

### 6a2 verification

- [ ] `make ci` passes.
- [ ] macOS app tests named above pass.
- [ ] Live: seed two pending goals, open D7 from the pill, set one Tomorrow, Apply, confirm N drops and the Tomorrow goal is gone from Today.
- [ ] Live: parent Tomorrow, listed child Keep Today, both still linked, both still markable Done.
- [ ] Live: one-pane and two-pane, including accessibility text size.
- [ ] Operator review of D7 before merge. This PR changes an interaction.

## 6b. Glyph, calendar scrollbar, optional nits

### Depends on

- [ ] Built off `main`. Does not wait for 6a1.
- [ ] Mugatu's banner glyph note: leading `clock.arrow.circlepath`, `ink.secondary`, `.accessibilityHidden(true)`.

### Banner glyph

In `TodayRolloverBanner`, add a leading `Image(systemName: "clock.arrow.circlepath")` in `TodayRolloverInk.secondary` (or the shared ink token if 30-05 lands). Hide it from VoiceOver. Banner copy and Review stay. Identifier `today-rollover-banner-glyph`. Test: glyph frame sits on the leading side of the banner text, and VoiceOver still reads the summary, not the symbol name.

### Calendar scrollbar

Bill's ask. Hide the Today calendar timeline indicator the same way PR #27 hid folded Goals and Tasks.

- `TodayCalendarTimelinePane`: on the pane `ScrollView` that is not embedded in a parent scroll, add `.scrollIndicators(.hidden)`.
- `TodaySpreadView.accessibilityFirstPane`: the accessibility calendar `ScrollView` also hides indicators.
- `TodayOnePaneView`: Schedule currently keeps `.automatic` on the accessibility outer scroll. Hide indicators when the Schedule segment is showing, including the inner timeline scroll at standard size.

Pin with `showsVerticalScrollIndicator == false`, matching `foldedGoalsAndTasksHidesVerticalScrollIndicator` in `TodayOnePaneTests`. Cover two-pane timeline, one-pane Schedule, and accessibility sizes. Two-pane Goals and Tasks keep the system indicator, as PR #27 left them.

The all-day strip already uses `showsIndicators: false`. Leave it.

### Optional nits

| Nit | Decision | Why |
| --- | --- | --- |
| 30-02 `SpreadSession` best-effort rollover and `lastRolloverCheckAt` | In 6a1. Delete `lastRolloverCheckAt` because nothing on `main` reads it outside tests. Keep rollover failure non-fatal. | Gilfoyle ruling 3. |
| 30-03 `RootShellView` `resolvedNow` uses `self.clock()` | Out of 6a1 and 6b. | 6b is glyph and scrollbar only. |
| 30-04 one `count > 0` check | In 6a2. | Pill and banner rules change in 6a2. |
| 30-05 share one ink token set | Out. | Touches `TodayInk`, `CalendarInk`, `TodayRolloverInk`, and header colours. Easy to blow the cap. |
| 30-06 `spanningHeader` reuses `TodayPaneMargins` | Out. | Header padding is already locked to PR #21 numbers. A refactor is not required for D7. |
| Quick-Add `TextField` placeholder follows Dynamic Type | Out. | Not D7. Do it in a later Today polish PR. |

### 6b production churn estimate

| File | Est. |
| --- | ---: |
| `TodayRolloverViews.swift` glyph and layout | 12 |
| `TodayCalendarTimelinePane.swift` | 2 |
| `TodaySpreadView.swift` | 2 |
| `TodayOnePaneView.swift` | 4 |
| 30-03 if included | 4 |
| 30-02 if Gilfoyle accepts and cap allows | 8 |
| **6b total** | **~20 to ~32** |

6b is under the target. Keep 30-05, 30-06, and the Quick-Add placeholder out.

### 6b tests

- `twoPaneCalendarHidesVerticalScrollIndicator`
- `onePaneScheduleHidesVerticalScrollIndicator`
- `accessibilityCalendarScrollHidesVerticalScrollIndicator`
- `twoPaneGoalsKeepsSystemScrollIndicators` stays green
- `bannerGlyphIsLeadingSecondaryAndHiddenFromVoiceOver`

### 6b verification

- [ ] `make ci` passes.
- [ ] Hosted tests show calendar `showsVerticalScrollIndicator == false`.
- [ ] Live: two-pane Today calendar scrolls with no visible indicator. One-pane Schedule same. Goals and Tasks two-pane indicator unchanged.
- [ ] Live: banner shows the clock glyph, VoiceOver still reads the unfinished-goals sentence.

## UX numbers mapped to tests

Only numbers and strings the UX doc actually locks.

| UX lock | Test |
| --- | --- |
| Three choices, each 44pt | `choiceButtonsMeetFortyFourPointHitArea` |
| Hit area 44×44 on pill and Review | `pillAndReviewMeetFortyFourPointHitArea` |
| Sub-goal indent 16pt, one step | `listedSubGoalIndentsSixteenPointsOnce` |
| Caption `.footnote`, `ink.secondary` | `subGoalCaptionUsesFootnoteSecondary` |
| Captions `Following parent goal` / `Your choice` / `Not cancelled with its parent` | `subGoalCaptionsMatchUXCopy` |
| Context `Sub-goal of <parent title>` and `arrow.turn.down.right` | `subGoalContextLineUsesParentTitle` |
| Selected fill `accent.primary`, white text, leading checkmark, selected trait | `selectedChoiceUsesAccentFillAndSelectedTrait` |
| Unselected `bg.card`, hairline, `ink.primary` | `unselectedChoiceUsesCardHairlinePrimary` |
| Start choice Keep Today | `reviewDraftStartsEveryListedGoalOnKeepToday` |
| Empty copy `Nothing to review` | `emptyStateShowsNothingToReview` |
| Banner copy singular and plural | existing `rolloverCopyUsesSingularAndPluralSummaries` |
| Banner fill `#FEF3C7`, border `#FDE68A` | existing `bannerTokensMatchUXLock` |
| Pill N > 0 fill `#FEF3C7`, border `#FDE68A`, `ink.primary` | `pendingPillUsesAmberFillBorderAndPrimaryInk` |
| Pill N = 0 `bg.secondary` and `ink.secondary` | `quietPillUsesSecondaryFillAndInk` |
| Banner hidden at N = 0, two panes only | existing hide tests, updated so the pill stays |
| VoiceOver follow announcements, singular and plural | `followAnnouncementsMatchUXCopy` |
| Glyph `clock.arrow.circlepath`, `ink.secondary`, accessibility hidden | `bannerGlyphIsLeadingSecondaryAndHiddenFromVoiceOver` |
| Calendar scrollbar hidden | `twoPaneCalendarHidesVerticalScrollIndicator` and the one-pane Schedule twin |
| Card padding 16pt, banner radius 14pt continuous | existing banner layout test, plus sheet card measure if Mugatu locks sheet card padding to the same tokens |
| Outer margins 24pt two panes, 20pt one pane | existing Today margin tests; sheet margins wait on Mugatu |

Strings the UX doc names but does not fully specify, so no test pins them yet: sheet title, summary labels for the `1 / 2 / 0` counts, Review button title if it is not exactly `Review`, Cancelled rollup note, Keep All Today placement, compact D7 layout, sheet column widths.

## Open questions

Do not guess these.

### Mugatu (UX)

1. UX Rev 2.3 §4.6 still says Pending Bill, do not build the review sheet choices until Bill answers whether a sub-goal may sit on a different day from its parent. SAD Rev 2.2 records Bill's 2026-12-27 yes. Confirm the Pending Bill gate is retired so 6a2 may build the choices.
2. D7 is drawn as inner landscape with two columns. What is the one-pane and compact sheet layout? What is the horizontal-fold layout?
3. Lock the missing D7 chrome: sheet title, Cancel / Done / Keep All Today / Apply placement, summary labels for Keep Today / Tomorrow / Cancel Goal counts, Review button title and style, Cancelled rollup note copy, and sheet margins.
4. After the sheet ships, what VoiceOver label does the quiet `Rollover` pill use when N is 0?
5. Confirm the banner `Review` button copy is exactly `Review`.

### Gilfoyle (architecture)

1. Confirm review Apply must stop using `RolloverPlanner.moves`, and that `applyReview` is the batch API SAD Flow 4 describes.
2. Confirm ADR-13 needs no `periodFits` change in Build 6, because the save check already shipped.
3. 30-02: SAD Flow 4 says every rollover run sets the in-memory last-checked timestamp. The nit says set it only on success, or drop `lastRolloverCheckAt`. Which rule wins?
4. Unlisted Done or Cancelled Day descendants: after a parent Apply to Tomorrow, do those descendants stay on today? This plan leaves them, because only listed goals receive review choices.

### Jared (product)

1. Confirm Keep All Today, empty state, and swipe-to-close still match the 2026-12-23 defaults after the SAD Rev 2.2 split-day lock.
2. Tasks still do not roll over. Confirm Build 6 stays Day goals only.

## Out of scope

- Build 7, removal of the `.folded` swipe branch
- Goals tab, Tasks tab, Vision
- Schema edits
- `periodFits` changes
- Dark mode
- Third-party packages
