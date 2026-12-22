# iPhone Duo Planner v2.0 — UX Design Specification

> **Status:** VISUAL LOCK (Overnight autonomous lock under Bill Morgan's 2026-12-21 10:45 PM CT directive; ready for Gilfoyle SAD V2 & Big Head Impl Spec; reviewable by Bill in the morning)
> **Owner:** Mugatu · UXD
> **Project:** iPhone Duo Planner (`wmfmorgan/duo-planner`, isolated from Mortang)
> **Platform:** Native iOS 18.0+ (Swift / SwiftUI, zero third-party packages)
> **Stitch Project ID:** `595991512701489180` (`iPhone Duo Planner v2.0`)
> **Stitch Design System:** `assets/7d2e7fe16a1f4953885b292b7d305d6a` (*Editorial Paper Planner*)
> **Contact Sheet:** `/workspace/duo-planner-v2-stitch/contact-sheet.png` (commit to `docs/ux/contact-sheet-v2.png` in docs PR)
> **Source Docs:**
> - [PRD v2.0](https://app.notion.com/p/43ec4bcef23881c9897be27af4bd6dd8) (LOCKED, 2026-12-21)
> - [Decisions](https://app.notion.com/p/43ec4bcef238810caf5bee2e0c66358f) (7 overnight product defaults)
> - [SAD Rev 1.0](https://app.notion.com/p/43ec4bcef238818caa3dd4c1d0db5f85) (v1 chassis baseline)

---

## 1. Locked Stitch Screen Inventory

Stitch is the visual lock; this specification supplies exact tokens, layout numbers, and interaction mechanics in sync with Stitch (never overriding it).

| ID | Screen Title | Posture / Device | Stitch Screen ID | Local PNG |
|---|---|---|---|---|
| **D1** | Today — Unfolded Two-Pane Spread | Unfolded Dual-Pane (`TABLET`) | `0691819a879e4d6aab00c71e608b4c96` | `D1_today_unfolded.png` |
| **D2** | Today — Folded Single-Pane Continuity | Folded Portrait 390×844pt (`MOBILE`) | `9f6b31573e8742b8b953284d8684a86f` | `D2_today_folded.png` |
| **D3** | Goals Tree & Inspector — Unfolded Two-Pane | Unfolded Dual-Pane (`TABLET`) | `0a6a7cfe3cf74951b59d7426dfa3a5d9` | `D3_goals_unfolded.png` |
| **D4** | Goals Inspector — Folded Single-Pane Push | Folded Portrait 390×844pt (`MOBILE`) | `dca372aa679248baaa92fe68dc5ad21f` | `D4_goals_folded.png` |
| **D5** | Tasks & Goal Link Inspector — Unfolded Two-Pane | Unfolded Dual-Pane (`TABLET`) | `02dbd99e04d8419aae83e6c358dffe83` | `D5_tasks_unfolded.png` |
| **D6** | Vision & Reflections — Unfolded Two-Pane | Unfolded Dual-Pane (`TABLET`) | `7ef5e85d85754734a4d4d475b3792f96` | `D6_vision_reflections_unfolded.png` |
| **D7** | Rollover Review — Unfolded Native Sheet | Unfolded Dual-Pane (`TABLET`) | `d4b8186ab3ee487b8644d597a167a796` | `D7_rollover_review.png` |

*Note on D3 capture:* Stitch's full-scroll export for D3 renders the bottom tab bar at the initial viewport fold height; in SwiftUI implementation, the native 4-tab `TabView` bar is always pinned to the bottom safe area across all screens.

---

## 2. Design System Tokens (*Editorial Paper Planner*)

Calm, tactile linen-bound paper planner aesthetic paired with native iOS 18.0+ SwiftUI precision. Light mode primary; zero muddy drop shadows; hierarchy via warm tonal stepping and `1px` hairline borders.

### 2.1 Surface, Ink & Accent Tokens (WCAG 2.2 AA Verified)

| Token | Hex | Usage | Contrast vs `#FFFFFF` | Contrast vs `#F7F5F0` |
|---|---|---|---|---|
| `bg.canvas` | `#F7F5F0` | Primary warm alabaster paper canvas | — | — |
| `bg.card` | `#FFFFFF` | Elevated cards, inputs, inspector panels | — | — |
| `bg.secondary` | `#EFECE5` | Soft linen inset containers, cascade strip, hinge gutter | — | — |
| `border.hairline` | `#E6E1D8` | `1px` card & list divider borders | — | — |
| `border.hinge` | `#DDD7CC` | `1px` vertical fold crease inside 24pt center gutter | — | — |
| `ink.primary` | `#1C1917` | Primary titles, body copy, active values | **17.6:1** (AAA) | **16.2:1** (AAA) |
| `ink.secondary` | `#57534E` | Subtitles, secondary labels, timestamps | **7.7:1** (AAA) | **7.1:1** (AAA) |
| `ink.tertiary` | `#6B655F` | Metadata, breadcrumbs, captions, Cancelled text | **5.8:1** (AA) | **5.3:1** (AA) |
| `accent.primary` | `#1D4ED8` | Royal Cobalt — active tabs, primary buttons, focus ring, progress fill | **6.7:1** (AA) | **6.2:1** (AA) |
| `accent.tint` | `#EFF6FF` | Selected tree/task row fill, secondary button bg | — | — |
| `banner.rollover.bg` | `#FEF3C7` | Rollover alert banner background | — | — |
| `banner.rollover.border` | `#FDE68A` | `1px` rollover banner border | — | — |
| `banner.complete.bg` | `#DCFCE7` | "All steps complete. Mark parent done?" banner bg | — | — |
| `banner.complete.border` | `#86EFAC` | `1px` completion prompt border | — | — |
| `semantic.destructive` | `#BA1A1A` | Destructive actions (Delete Subtree, Delete Task) | **6.4:1** (AA) | **5.9:1** (AA) |

### 2.2 Eight Fixed MortangOS Domain Tokens (v2.0)

Root-locked on Life/root goals and inherited recursively by all descendants. Every badge pair exceeds WCAG 2.2 AA (≥ 4.5:1 text-on-tint; ≥ 3.0:1 dot-on-white).

| Domain | Text Hex | Pill Fill Hex | Accent Dot Hex | Text/Fill Contrast |
|---|---|---|---|---|
| **Marital** | `#9D174D` | `#FCE7F3` | `#BE185D` | **6.6:1** |
| **Social** | `#92400E` | `#FEF3C7` | `#D97706` | **6.4:1** |
| **Career** | `#1D4ED8` | `#DBEAFE` | `#2563EB` | **5.5:1** |
| **Family** | `#0F766E` | `#CCFBF1` | `#0D9488` | **5.1:1** |
| **Health** | `#15803D` | `#DCFCE7` | `#16A34A` | **4.9:1** |
| **Recreation** | `#9A3412` | `#FFEDD5` | `#EA580C` | **6.2:1** |
| **Spiritual** | `#6D28D9` | `#EDE9FE` | `#7C3AED` | **5.9:1** |
| **Financial** | `#3F6212` | `#ECFCCB` | `#4D7C0F` | **6.7:1** |

*(Note: Social and Recreation pill text tokens are darkened to `#92400E` and `#9A3412` for guaranteed ≥ 6:1 contrast on light pills while visually matching the Stitch renders.)*

### 2.3 Four-State Status Tokens (Shared by Goals & Tasks)

| Status | Text Hex | Pill Fill Hex | SF Symbol | Rollup Rule |
|---|---|---|---|---|
| **To Do** | `#44403C` | `#F5F5F4` | `circle` | Active — counts in denominator |
| **Doing** | `#1D4ED8` | `#DBEAFE` | `circle.lefthalf.filled` | Active — counts in denominator |
| **Done** | `#15803D` | `#DCFCE7` | `checkmark.circle.fill` | Complete — counts in numerator & denominator |
| **Cancelled** | `#6B655F` | `#E7E5E4` | `minus.circle` (+ strikethrough title) | **Excluded** from numerator & denominator |

### 2.4 Typography (Native iOS Dynamic Type)

Use native Apple `SF Pro Display` / `SF Pro Text` via SwiftUI semantic `Font` styles so Dynamic Type scales cleanly up to 200% (`.accessibility3`+). Apply `.monospacedDigit()` to all times, dates, counts, and rollup percentages.

| Role | SwiftUI Style | Default Size / Weight | Line Height |
|---|---|---|---|
| Screen Large Title | `.largeTitle.bold()` | 34pt Bold (28pt folded) | 41pt / 34pt |
| Pane / Card Headline | `.title2.weight(.semibold)` | 22pt Semibold | 28pt |
| Section Header | `.caption.weight(.semibold)` (uppercase, +0.06em tracking) | 12pt Semibold | 16pt |
| Goal / Task Title | `.body.weight(.medium)` | 17pt Medium | 22pt |
| Body / Notes | `.subheadline` | 15pt Regular | 21pt |
| Breadcrumb / Metadata | `.footnote` | 13pt Regular | 18pt |
| Status & Domain Pills | `.caption.weight(.semibold)` | 12pt Semibold | 16pt |

### 2.5 Spacing, Radii & Elevation

- **Outer Margins:** `20pt` horizontal on Folded (`390pt`), `24pt` outer horizontal on Unfolded panes.
- **Card Padding:** `16pt` internal padding; `12pt` vertical gap between sibling cards; `20pt` between sections.
- **Corner Radii:** Cards & Banners `14pt` continuous (`.rect(cornerRadius: 14, style: .continuous)`); Primary/Secondary Buttons `12pt`; Input Fields `10pt`; Status/Domain Pills `Capsule()`.
- **Elevation:** Zero drop shadows. Use `#FFFFFF` on `#F7F5F0` with `1px` (`1 / displayScale` or `1pt`) `#E6E1D8` hairline border.

---

## 3. Layout Geometry & Fold/Unfold Continuity

### 3.1 Unfolded Two-Pane Spread (`DisplayPosture.unfolded`)
- Triggered via `horizontalSizeClass == .regular` or unfolded aspect ratio (plus `#if DEBUG` Fold/Unfold simulator toggle per SAD §1).
- **Split Proportion:** `50% / 50%` equal two-page spread separated by a **`24pt` center hinge safe gutter** (`#EFECE5` fill with centered `1px #DDD7CC` vertical crease).
- **Hinge Safety Rule:** Zero text, cards, buttons, or popover anchors may cross the center `24pt` gutter. Even full-spread sheets (D7 Rollover Review) split their content cleanly across left and right columns around the center gutter.
- **Per-Tab Spreads:**
  - **Today (D1):** Left = Read-only EventKit Apple Calendar timeline (7 AM–8 PM, scrollable); Right = Rollover banner + Quick-Add + Today's Goals & Tasks.
  - **Goals (D3):** Left = Filterable 6-level Strategic Goal Backlog Tree (with timeframe jump pills `All | Life | Year | Qtr | Month | Week | Day`); Right = Live Goal Inspector with Pinned Ancestor Cascade Strip.
  - **Tasks (D5):** Left = Filterable Tasks list (`All | Today | Standalone | Goal-Linked | Doing | Done`) + Quick-Add; Right = Live Task Detail & Optional Goal Link Inspector.
  - **Vision (D6):** Left = Ideal Self / 10-Yr / 5-Yr / 1-Yr Vision + 8 Fixed Domains grid; Right = Periodic Reflections (`Day | Week | Month | Quarter`) editor + append-only history.

### 3.2 Folded Single-Pane Continuity (`DisplayPosture.folded`, 390×844pt)
- **Zero State or Scroll Loss:** Selection IDs (`selectedGoalID`, `selectedTaskID`, active draft text, scroll offset) live in shared tab-scoped state above the posture switcher. Folding mid-edit keeps the active inspector pushed on top of the `NavigationStack` with the exact unsaved cursor/draft intact; unfolding expands the tree beside it seamlessly.
- **Today Folded (D2):** Native segmented switcher (`Goals & Tasks | Schedule`) plus a compact `"Next on Apple Calendar (Read-only)"` strip above Quick-Add so the next time block stays visible without leaving the Goals & Tasks list.
- **Goals Folded (D4):** Tapping a goal pushes the Goal Inspector onto the `NavigationStack` (`‹ Goals`) with the **Pinned Ancestor Cascade Strip** locked directly below the navigation bar.

### 3.3 Navigation Chrome & Zero Stacked Modals
- **Persistent 4-Tab Bar:** Native iOS 18.0+ `TabView` pinned to bottom safe area on both postures:
  1. `Today` (`calendar.day.timeline.left`)
  2. `Goals` (`list.bullet.indent`)
  3. `Tasks` (`checkmark.square`)
  4. `Vision` (`sparkles`)
- **Zero Stacked Modals:** Goal editing (D3/D4), Task editing & goal linking (D5), and Vision/Reflection editing (D6) happen inline in the live Inspector pane (unfolded) or single-depth `NavigationStack` push (folded). Only **Rollover Review (D7)** uses a single-layer native sheet/presentation, and **Subtree Cascade Delete** uses a native iOS `confirmationDialog` / `alert`. Never stack a modal on top of another modal.
- **Tap Targets:** Every interactive control (status circles, disclosure chevrons, filter chips, quick-add submit, ancestor crumbs, rollover action buttons) enforces a minimum **`44×44pt`** hit area (`.contentShape(Rectangle())` + `.frame(minWidth: 44, minHeight: 44)`).

---

## 4. Component & Interaction Specifications

1. **Inline Title-Only Quick-Add (D1–D5):**
   - Single-line white card (`minHeight: 44pt`) with `+` leading glyph and return/submit button.
   - Pressing Return creates the Goal (default `To Do`, current timeframe) or Task (default `To Do`, `goal_id = nil`) immediately and selects it in the Inspector if unfolded — zero modal interruption.
   - When adding a **Child Goal** inside the Goal Inspector (D3/D4), the new child automatically inherits the root-locked `domain` and pre-fills `description`, `motivation`, and `tags` from its parent as editable defaults.
2. **Pinned Ancestor Cascade Strip (D3, D4):**
   - Sticky `#EFECE5` bar locked at the top of the Goal Inspector (`minHeight: 44pt`), horizontally scrollable with `›` chevrons (`Life: Thriving Health › Year: Half Marathon › Q1: Build Aerobic Base`).
   - Tapping any ancestor crumb immediately navigates the Inspector to that ancestor goal without losing tree context.
3. **Live Recursive Progress Rollup & Parent-Done Prompt (D1–D4):**
   - Formula: `doneCount / activeCount` where `activeCount = count(status in [To Do, Doing, Done])` across the recursive subtree. `Cancelled` goals are excluded from both numerator and denominator and annotated subtly (`1 cancelled excluded`).
   - Progress bar: `6pt` height capsule track (`#E6E1D8`), `#1D4ED8` active fill (`#15803D` when `100%`).
   - **Parent-Done Prompt (D4):** When the user marks the last remaining `To Do` or `Doing` child as `Done`, show an inline green banner inside the parent Goal Inspector (and toast/banner on Today if triggered there): `"All steps complete. Mark parent done?"` with `Mark Done` and `Not Yet` buttons (44pt height).
4. **4-State Status Cycling & Segmented Control:**
   - In list rows: tapping the status pill cycles or opens a crisp native iOS `Menu` (`To Do / Doing / Done / Cancelled`) so switching straight to `Cancelled` or `Done` takes one gesture without a modal.
   - In Inspector panes: native 4-segment control (`To Do | Doing | Done | Cancelled`).
5. **EventKit Read-Only Apple Calendar (D1, D2):**
   - Strictly read-only (`EKEventStore`). Displays time-blocks with left domain/calendar color bar and subtle tinted fill, plus a `#1D4ED8` current-time indicator line.
   - Empty/denied EventKit state shows a calm inline card in the left pane with an `Open Settings` link — never blocks Goals & Tasks.
6. **Rollover Review (D7):**
   - Auto-rolls unfinished (`To Do` / `Doing`) past-due Day goals to Today on day open and surfaces the compact `Rollover (N)` pill in the Today nav bar + subtle amber banner.
   - Also exposes a `"Run Manual Rollover Check"` control inside D7.
   - Each unfinished item offers three 44pt one-tap choices: `Keep Today`, `Tomorrow`, or `Cancel` (with calm note that `Cancelled` is excluded from progress rollups).
7. **Subtree Cascade Delete Confirmation (D3, D4):**
   - Tapping `Delete Subtree (N descendants)…` opens a native iOS destructive alert stating the exact descendant count: `"Delete '<Title>' and its N descendant goals? This removes them from this device and iCloud."` with `Delete Subtree` (destructive) and `Cancel`.
8. **Tasks Optional Goal Link (D5):**
   - Tasks default to `Standalone` (`goal_id == nil`).
   - Inspector displays an `Optional Goal Link` card showing the linked goal's domain pill and ancestor cascade path, with inline `Change Goal` (inline searchable goal picker list inside the inspector, not a stacked modal) and `Unlink` actions.
9. **Vision & Append-Only Periodic Reflections (D6):**
   - Left pane switches cleanly between `Ideal Self` (`Success`, `Principles`, `Non-Negotiables`, `Regrets to Avoid`) and `10-Yr | 5-Yr | 1-Yr` (`Vision`, `Gaps`, `Next Steps`), plus the 2×4 `8 Life Domains` overview grid.
   - Right pane switches between `Day | Week | Month | Quarter` reflection editors (`Wins` + `Improvements`). Saving appends an immutable dated entry to `Reflection History (Append-Only)`.

---

## 5. Accessibility (WCAG 2.2 AA) & Delight Pass

### 5.1 Accessibility
- **Contrast:** All text tokens ≥ 4.5:1 (primary ink 16.2:1+, tertiary ink 5.3:1+, all 8 domain pills 4.9:1–6.7:1); all UI strokes, dots, and progress fills ≥ 3.0:1.
- **VoiceOver:**
  - Goal rows announce: `"<Title>, <Timeframe> goal, <Domain> domain, status <Status>, <Percent>% complete, <Done> of <Active> active steps done"` with custom accessibility actions (`Mark Done`, `Mark Doing`, `Mark Cancelled`, `Inspect Goal`).
  - Pinned Ancestor Cascade Strip uses `.accessibilityElement(children: .contain)` with `"Ancestor path"` label and individual tappable crumbs.
  - EventKit timeline blocks announce `"<Event Title>, <Start> to <End>, read-only Apple Calendar event"`.
- **Dynamic Type (200%):** At `.accessibility3` and above, horizontal pill rows (`Status` + `Domain`) wrap vertically via `ViewThatFits` / `Layout`; inspector segmented controls switch to vertical stacked pickers so zero text truncates or overlaps at 390pt width.
- **Reduce Motion:** When `accessibilityReduceMotion` is enabled, fold/unfold transitions and progress bar updates use instant crossfade (`.animation(.none)` or subtle opacity) instead of spring slides.

### 5.2 Delight Pass
- **Tactile Paper Hinge:** Unfolded spreads feature a subtle `24pt` warm linen spine with a `1px` center crease so the Duo feels like an opened fine-stationery planner rather than two cramped web columns.
- **Micro-Haptics:** Native `sensoryFeedback(.success)` on marking a goal `Done` or accepting `"All steps complete. Mark parent done?"`; subtle `.selection` haptic when switching statuses or tapping ancestor crumbs.
- **Non-Punitive Cancellation:** Marking a goal `Cancelled` smoothly animates the parent's recursive rollup bar upward (excluding the cancelled item from the denominator) with calm copy — reinforcing that pruning scope is healthy planning, not failure.