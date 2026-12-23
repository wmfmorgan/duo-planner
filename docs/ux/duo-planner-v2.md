# iPhone Duo Planner v2.0 — UX Design Specification

> **Status:** VISUAL LOCK — current as of 2026-12-23 and aligned with [SAD Rev 2.1](https://app.notion.com/p/43ec4bcef238818caa3dd4c1d0db5f85) (locked system design; overnight autonomous lock under Bill Morgan's 2026-12-21 directive)
> **Owner:** Mugatu · UXD
> **Project:** iPhone Duo Planner (`wmfmorgan/duo-planner`, isolated from Mortang)
> **Platform:** Native iOS 18.0+ (Swift / SwiftUI, zero third-party packages)
> **Stitch Project ID:** `595991512701489180` (`iPhone Duo Planner v2.0`)
> **Stitch Design System:** `assets/7d2e7fe16a1f4953885b292b7d305d6a` (*Editorial Paper Planner*)
> **Contact Sheet:** `docs/ux/contact-sheet-v2.png`
> **Source Docs:**
> - [PRD v2.0](https://app.notion.com/p/43ec4bcef23881c9897be27af4bd6dd8) (LOCKED, 2026-12-21)
> - [Decisions](https://app.notion.com/p/43ec4bcef238810caf5bee2e0c66358f) (7 overnight product defaults)
> - [SAD Rev 2.1](https://app.notion.com/p/43ec4bcef238818caa3dd4c1d0db5f85) (locked 2026-12-23)
> - [SAD Rev 2.1 §1 Constraints](https://app.notion.com/p/390c4bcef23883bf835d01aadd89e1c2) and [SAD Rev 2.1 §3 Components](https://app.notion.com/p/e15c4bcef238839abe05813046ace47e) (LOCKED; system tab placement and all orientations, Bill 2026-12-23)

---

## 1. Locked Stitch Screen Inventory

Stitch is the visual lock; this specification supplies exact tokens, layout numbers, and interaction mechanics in sync with Stitch (never overriding it).

| ID | Screen Title | Posture / Device | Stitch Screen ID | Local PNG |
|---|---|---|---|---|
| **D1** | Today — Two-Pane Spread | Inner display, landscape, flat · two panes · vertical side tabs | `0630ef395b19446293a96dadaf67a5a6` | `D1_today_inner_landscape.png` |
| **D2** | Today — Single-Pane Continuity | Outer display, portrait · one pane · vertical side tabs | `bb94f035a335419f8801e41b5b87bbf1` | `D2_today_outer_portrait.png` |
| **D3** | Goals Tree & Inspector — Two-Pane | Inner display, landscape, flat · two panes · vertical side tabs | `0e5d5dc54c0c4700a7dea7c285d2991d` | `D3_goals_inner_landscape.png` |
| **D4** | Goals Inspector — Single-Pane Push | Outer display, portrait · one pane · vertical side tabs | `ca4fa41a2ed544b98539f78052edffd7` | `D4_goals_outer_portrait.png` |
| **D5** | Tasks & Goal Link Inspector — Two-Pane | Inner display, landscape, flat · two panes · vertical side tabs | `26d37ffbb27d4d51b21b85501bb0b843` | `D5_tasks_inner_landscape.png` |
| **D6** | Vision & Reflections — Two-Pane | Inner display, landscape, flat · two panes · vertical side tabs | `297320cc19414faa8ac2f2f207d2296a` | `D6_vision_inner_landscape.png` |
| **D7** | Rollover Review — Native Sheet | Inner display, landscape, flat · sheet split into two columns | `97c0692078a449048441c915074f5758` | `D7_rollover_inner_landscape.png` |
| **D8** | Today — Two-Pane Spread, Inner Portrait | Inner display, portrait, flat · two panes · horizontal bottom tabs | `36e86a9d4e984c2da14339fdbb9616c6` | `D8_today_inner_portrait.png` |
| **D9** | Today — Single-Pane, Outer Landscape | Outer display, landscape · one pane · vertical side tabs | `34df811ddbe94db59409ae21a2916ce8` | `D9_today_outer_landscape.png` |
| **D10** | Today — Partly Folded, Vertical Fold | Inner display, landscape, partly folded · gutter centred on the fold · vertical side tabs | `f5200324ec624a32a0245c1ebe676c79` | `D10_today_partly_folded_vertical_fold.png` |
| **D11** | Goals Tree & Inspector — Partly Folded, Horizontal Fold | Inner display, portrait, partly folded · panes stacked above and below the fold · horizontal bottom tabs | `8b456a915ae64bff8751dea52cc971ae` | `D11_goals_partly_folded_horizontal_fold.png` |
| **D12** | Goals Tree & Inspector — Large iPhone Landscape | Large regular-width iPhone (not Duo), landscape · two panes · horizontal bottom tabs | `9503df86b4434fd981e3eb3987448ad2` | `D12_goals_large_iphone_landscape.png` |

*Stitch titles:* some Stitch screen titles still carry the source screen's name (for example a D8 or D11 title that names D1 or D3). The Stitch screen IDs in this table are authoritative.

*Retired screens (v2.0, superseded by the Rev 2.1 redraw):* D1 `0691819a879e4d6aab00c71e608b4c96`, D2 `9f6b31573e8742b8b953284d8684a86f`, D3 `0a6a7cfe3cf74951b59d7426dfa3a5d9`, D4 `dca372aa679248baaa92fe68dc5ad21f`, D5 `02dbd99e04d8419aae83e6c358dffe83`, D6 `7ef5e85d85754734a4d4d475b3792f96`, D7 `d4b8186ab3ee487b8644d597a167a796`. They are RETIRED and must not be built from; the Stitch tools cannot rename or mark a screen, so this list is the record.

*Drawing frames:* The Duo frame proportions used in Stitch are provisional and unconfirmed by Apple; they are drawing proportions only, not layout rules. Layout follows width (size class) and posture, never a device size.
*Note on tab bars:* The tab bar in every screen is the plain system `TabView` bar, drawn where the system places it (§3.3). It is never a custom bar, and the app does not assume a bottom bar on every screen.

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
| `border.hinge` | `#DDD7CC` | `1px` fold crease inside the gutter (`24pt` minimum width or height per §3.1; vertical between side-by-side panes, horizontal between stacked panes) | — | — |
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

- **Outer Margins:** `20pt` horizontal in one-pane (compact width) layouts, `24pt` outer horizontal on two-pane panes.
- **Card Padding:** `16pt` internal padding; `12pt` vertical gap between sibling cards; `20pt` between sections.
- **Corner Radii:** Cards & Banners `14pt` continuous (`.rect(cornerRadius: 14, style: .continuous)`); Primary/Secondary Buttons `12pt`; Input Fields `10pt`; Status/Domain Pills `Capsule()`.
- **Elevation:** Zero drop shadows. Use `#FFFFFF` on `#F7F5F0` with `1px` (`1 / displayScale` or `1pt`) `#E6E1D8` hairline border.

---

## 3. Layout Geometry & Fold/Unfold Continuity

### 3.1 Two-Pane Spread (`DisplayPosture.unfolded`)
- Triggered when `horizontalSizeClass == .regular` (plus `#if DEBUG` Fold/Unfold simulator toggle per SAD §1). The rule is about width, not the device, and layout is never driven by orientation; all orientations are supported. On iPhone Duo the inner display is regular width in every orientation; large iPhones in landscape are also regular width (D12). The Rev 2.0 aspect-ratio trigger is removed.
- **Split Proportion, flat display:** `TwoPageSpreadShell` keeps the fixed `50% / 50%` split and the **`24pt` center spine** (`#EFECE5` fill with centered `1px #DDD7CC` crease). The fold's division region is inactive when the device is fully open, so the spine is a design element there.
  - *Flat display (SAD Rev 2.1 §3):* On a flat display, the 50/50 split is measured across the shell's content width after safe-area insets, including a vertical tab bar, not the full display. The `24pt` spine is centred in that width, so beside a side tab bar it does not line up with the physical fold. That is accepted.
- **Partly open, vertical division** (iOS 27.1+, `GeometryProxy.reservedRegions(kind: .division)`; D10): On a partly folded vertical fold, the gutter is centred on the division `frame` Apple's API returns, with width `max(24pt, frame width)`. Each pane takes the content space on its own side, so the pane beside the tab bar is narrower. 50/50 does not apply.
- **Partly open, horizontal division** (D11): On a partly folded horizontal fold, gutter height is `max(24pt, frame height)`, centred on the division frame. The stacked panes may be unequal. The panes stack above and below the division, separated by the same linen gutter with a `1px` crease, running horizontally. In portrait the inner display keeps horizontal bottom tabs.
- **Geometry (SAD Rev 2.1 §3):** The division frame and the content bounds are read in the shell's own `GeometryProxy` coordinates. No hardcoded bar, display, or fold sizes.
- **Older iOS** (no reserved-region API): the fixed 50/50 split and `24pt` spine are used, measured as on a flat display (see *Flat display* above).
- **Hinge Safety Rule:** Zero text, cards, buttons, or popover anchors may cross the gutter or division, including between stacked panes. Even full-spread sheets (D7 Rollover Review) split their content cleanly across left and right columns around the gutter; on iPhone Duo the system also moves sheets, alerts, and context menus to account for the fold.
- **Per-Tab Spreads:**
  - **Today (D1):** Left = Read-only EventKit Apple Calendar timeline (7 AM–8 PM, scrollable); Right = Rollover banner + Quick-Add + Today's Goals & Tasks.
  - **Goals (D3):** Left = Filterable 6-level Strategic Goal Backlog Tree (with timeframe jump pills `All | Life | Year | Qtr | Month | Week | Day`); Right = Live Goal Inspector with Pinned Ancestor Cascade Strip.
  - **Tasks (D5):** Left = Filterable Tasks list (`All | Today | Standalone | Goal-Linked | Doing | Done`) + Quick-Add; Right = Live Task Detail & Optional Goal Link Inspector.
  - **Vision (D6):** Left = Ideal Self / 10-Yr / 5-Yr / 1-Yr Vision + 8 Fixed Domains grid; Right = Periodic Reflections (`Day | Week | Month | Quarter`) editor + append-only history.

### 3.2 Single-Pane Continuity (`DisplayPosture.folded`, compact horizontal size class)
- **Zero State or Scroll Loss:** Selection IDs (`selectedGoalID`, `selectedTaskID`, active draft text, scroll offset) live in shared tab-scoped state above the posture switcher. Folding mid-edit keeps the active inspector pushed on top of the `NavigationStack` with the exact unsaved cursor/draft intact; unfolding expands the tree beside it seamlessly.
- **Today Folded (D2):** Native segmented switcher (`Goals & Tasks | Schedule`) plus a compact `"Next on Apple Calendar (Read-only)"` strip above Quick-Add so the next time block stays visible without leaving the Goals & Tasks list.
- **Goals Folded (D4):** Tapping a goal pushes the Goal Inspector onto the `NavigationStack` (`‹ Goals`) with the **Pinned Ancestor Cascade Strip** locked directly below the navigation bar.

### 3.3 Navigation Chrome & Zero Stacked Modals
- **Persistent 4-Tab Bar, system placement:** Native iOS 18.0+ `TabView`. The four tabs follow the system's placement (Bill, 2026-12-23); the app does not pin the tab bar to the bottom and does not override vertical presentation. Each tab keeps an icon and a title so the system can present it vertically.
  - **iPhone Duo, vertical side tabs:** outer display in any orientation, and inner display in landscape (flat or partly folded). On the outer display the bar follows the camera side, so in landscape it can be left or right; on the inner display in landscape it is on the right edge. The frames draw it on the right. The frames draw icons only, following Apple's figures; the system decides whether labels are shown. From top to bottom on that side the system places the status bar, toolbar/navigation items, then the tab bar items.
  - **iPhone Duo, horizontal tabs:** inner display in portrait, flat or partly folded (D8, D11). Standard bottom tab bar.
  - **Other iPhones:** the tab bar stays where the system puts it, the horizontal bottom bar (D12).
  - Content is laid out in the safe area beside a vertical bar, so the content area is asymmetric; pane controls stay with the pane they affect. The frames keep search, overflow and other header actions in the pane headers, while the system may move toolbar items that have icons into the vertical bar above the tabs; that is expected and must not be overridden.
  - Tab order and icons:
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
- **Dynamic Type (200%):** At `.accessibility3` and above, horizontal pill rows (`Status` + `Domain`) wrap vertically via `ViewThatFits` / `Layout`; inspector segmented controls switch to vertical stacked pickers so zero text truncates or overlaps at compact one-pane widths (`390pt` tested width).
- **Reduce Motion:** When `accessibilityReduceMotion` is enabled, fold/unfold transitions and progress bar updates use instant crossfade (`.animation(.none)` or subtle opacity) instead of spring slides.

### 5.2 Delight Pass
- **Tactile Paper Hinge:** Two-pane spreads use a warm linen gutter (`bg.secondary`, at least `24pt` per §3.1 — fixed `24pt` centre spine when flat; centred on Apple's division frame when partly folded) with a `1px` centre crease (`border.hinge`) so the Duo feels like an opened fine-stationery planner rather than two cramped web columns.
- **Micro-Haptics:** Native `sensoryFeedback(.success)` on marking a goal `Done` or accepting `"All steps complete. Mark parent done?"`; subtle `.selection` haptic when switching statuses or tapping ancestor crumbs.
- **Non-Punitive Cancellation:** Marking a goal `Cancelled` smoothly animates the parent's recursive rollup bar upward (excluding the cancelled item from the denominator) with calm copy — reinforcing that pruning scope is healthy planning, not failure.

---

## Changelog

- **Rev 2.1 screens (2026-12-23):** Redrawn D1–D7 and added D8–D12 for SAD Rev 2.1: system tab placement (vertical side tabs on the Duo outer display and inner landscape; horizontal bottom tabs on inner portrait and other iPhones), all orientations, width-based posture, outer-display frames in Duo proportions instead of 390×844, partly folded vertical and horizontal folds, and large-iPhone landscape. v2.0 screen IDs listed as retired in §1.
- **Rev 2.1 screens, review fixes (2026-12-23):** D12 tab icons changed to the shared set; D11 horizontal gutter with `24pt` minimum height, centred on the division frame from Apple's API; D6 sans-serif fallback restored and domain chips laid out two per row; D8 right-pane titles wrap to two lines with chips on their own row and the quick-add placeholder shown in full; side tab icons aligned across screens (D3, D5, D6 with D1; D4 with D2). Screen IDs updated for D3, D4, D5, D6, D8, D11 and D12. §1 retired note and §3.3 vertical-bar notes reworded.
- **Pane-width rules (2026-12-23):** SAD Rev 2.1 §3 pane-width and gutter rules settled in §3.1 (flat 50/50 across shell content width, partly folded vertical/horizontal division frames, shell-local geometry).
