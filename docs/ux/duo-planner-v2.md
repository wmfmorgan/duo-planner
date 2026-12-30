# iPhone Duo Planner v2.0 — UX Design Specification

> **Status:** VISUAL LOCK. v2.0 was locked overnight under Bill Morgan's 2026-12-21 directive. **Rev 2.2** and **Rev 2.3** are dated 2026-12-23 and aren't part of that directive: their Today rulings are by Mugatu · UXD, and Rev 2.2's D7 sub-goal rules come from Jared's "Follow-up on Rollover Review". **Rev 2.4** (2026-12-29) locks the D7 Rollover Review chrome and its one-pane and horizontal-fold layouts, and retires the §4.6 Pending Bill gate on the review choices. The §4.5 calendar-prompt item marked Pending Bill is not settled. Aligned with [SAD Rev 2.2](https://app.notion.com/p/43ec4bcef238818caa3dd4c1d0db5f85) (locked 2026-12-27).
> **Owner:** Mugatu · UXD
> **Project:** iPhone Duo Planner (`wmfmorgan/duo-planner`, isolated from Mortang)
> **Platform:** Native iOS 18.0+ (Swift / SwiftUI, zero third-party packages)
> **Stitch Project ID:** `595991512701489180` (`iPhone Duo Planner v2.0`)
> **Stitch Design System:** `assets/7d2e7fe16a1f4953885b292b7d305d6a` (*Editorial Paper Planner*)
> **Contact Sheet:** `docs/ux/contact-sheet-v2.png`
> **Source Docs:**
> - [PRD v2.0](https://app.notion.com/p/43ec4bcef23881c9897be27af4bd6dd8) (LOCKED, 2026-12-21)
> - [Decisions](https://app.notion.com/p/43ec4bcef238810caf5bee2e0c66358f) (7 overnight product defaults)
> - [SAD Rev 2.2](https://app.notion.com/p/43ec4bcef238818caa3dd4c1d0db5f85) (locked 2026-12-27)
> - [SAD Rev 2.2 §1 Constraints](https://app.notion.com/p/390c4bcef23883bf835d01aadd89e1c2) and [SAD Rev 2.2 §3 Components](https://app.notion.com/p/e15c4bcef238839abe05813046ace47e) (LOCKED; system tab placement and all orientations, Bill 2026-12-23)

---

## 1. Locked Stitch Screen Inventory

Stitch is the visual lock; this specification supplies exact tokens, layout numbers, and interaction mechanics in sync with Stitch. It never overrides Stitch, except where this document names a difference from a frame: there the frame is inaccurate, and this document wins until the frame is corrected.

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
| **D13** | Today — Partly Folded, Horizontal Fold | Inner display, portrait, partly folded · panes stacked above and below the fold · horizontal bottom tabs | `8fd1883d0c3345469aa5bb203f7099f9` | `D13_today_partly_folded_horizontal_fold.png` |
| **D14** | Rollover Review — Compact One-Pane | Outer display, portrait · one pane · native sheet, single scrolling column | `107e595002bb4cbc87b28793e08273bb` | `D14_rollover_compact.png` |
| **D15** | Rollover Review — Horizontal Fold | Inner display, portrait, partly folded · sheet in the lower pane, single scrolling column | `7c42e6b0d68d4e419253942afee7316f` | `D15_rollover_horizontal_fold.png` |
| **R1e** | Today's Tasks — Populated: Overdue, Due today, completed today ticked | One pane | `f0be3ea077d7450fbcf7a06a542d1c14` | `reminders-shots/R1e_f0be3ea077d7450fbcf7a06a542d1c14.png` |
| **R2d** | Today's Tasks — Populated | Narrow two-pane | `8f079f1cc9c34292b3fd29530e2489a7` | `reminders-shots/R2d_8f079f1cc9c34292b3fd29530e2489a7.png` |
| **R3e** | Today's Tasks — Populated, accessibility size, scrolled to Today's Tasks | One pane, AX | `efaf7aaa64bf4c078cc5a3299451fd60` | `reminders-shots/R3e_efaf7aaa64bf4c078cc5a3299451fd60.png` |
| **R4d** | Today's Tasks — Populated, xxxLarge | Narrow two-pane, large text | `9b38fe6529824148a701422328748c4d` | `reminders-shots/R4d_9b38fe6529824148a701422328748c4d.png` |
| **R5** | Today's Tasks — Not connected | One pane | `52a235c9b4b54753aaba6161e1fb095c` | `reminders-shots/R5_52a235c9b4b54753aaba6161e1fb095c.png` |
| **R6b** | Today's Tasks — Not connected | Narrow two-pane | `4d45eb4bd1df4250ba716c52ea198bb4` | `reminders-shots/R6b_4d45eb4bd1df4250ba716c52ea198bb4.png` |
| **R7** | Today's Tasks — Not connected, accessibility size | One pane, AX | `889bb2bc6e354c98bf8a6f6dea420d9d` | `reminders-shots/R7_889bb2bc6e354c98bf8a6f6dea420d9d.png` |
| **R8** | Today's Tasks — Denied, Open Settings | One pane | `45656ec237f84682ba46eff3a10c284a` | `reminders-shots/R8_45656ec237f84682ba46eff3a10c284a.png` |
| **R9** | Today's Tasks — Restricted | One pane | `c2dfba8bed844dfda77a31815794cd96` | `reminders-shots/R9_c2dfba8bed844dfda77a31815794cd96.png` |
| **R10** | Today's Tasks — Choose lists | One pane | `303f5da75321470f8617744ad5c6ce3c` | `reminders-shots/R10_303f5da75321470f8617744ad5c6ce3c.png` |
| **R11** | Today's Tasks — Empty | One pane | `fb3054392cac41b8bc25027098db3fea` | `reminders-shots/R11_fb3054392cac41b8bc25027098db3fea.png` |
| **R12e** | Today's Tasks — Error toast | One pane | `48d39aaa8e3443ca9deff951b93ac418` | `reminders-shots/R12e_48d39aaa8e3443ca9deff951b93ac418.png` |
| **R13b** | Reminder Lists sheet | One pane | `6136cbc8f3cc4a039b1ccf3140491ca7` | `reminders-shots/R13b_6136cbc8f3cc4a039b1ccf3140491ca7.png` |
| **R14d** | Reminder Lists sheet | Narrow two-pane | `107076b2622e49e1837e231f93af7ca4` | `reminders-shots/R14d_107076b2622e49e1837e231f93af7ca4.png` |
| **R15** | Reminder Lists sheet, accessibility size | One pane, AX | `b7c4ab94c68c45aeb297311e1df8b86a` | `reminders-shots/R15_b7c4ab94c68c45aeb297311e1df8b86a.png` |

*Stitch titles:* some Stitch screen titles still carry the source screen's name (for example a D8 or D11 title that names D1 or D3; D13's title still ends in "Placeholder" and its stored device type is DESKTOP, though its HTML draws the D11-sized inner portrait frame). The Stitch screen IDs in this table are authoritative.

*Retired screens (v2.0, superseded by the Rev 2.1 redraw):* D1 `0691819a879e4d6aab00c71e608b4c96`, D2 `9f6b31573e8742b8b953284d8684a86f`, D3 `0a6a7cfe3cf74951b59d7426dfa3a5d9`, D4 `dca372aa679248baaa92fe68dc5ad21f`, D5 `02dbd99e04d8419aae83e6c358dffe83`, D6 `7ef5e85d85754734a4d4d475b3792f96`, D7 `d4b8186ab3ee487b8644d597a167a796`. They are RETIRED and must not be built from; the Stitch tools cannot rename or mark a screen, so this list is the record.

*Drawing frames:* The Duo frame proportions used in Stitch are provisional and unconfirmed by Apple; they are drawing proportions only, not layout rules. Layout follows width (size class) and posture, never a device size.
*Note on tab bars:* The tab bar in every screen is the plain system `TabView` bar, drawn where the system places it (§3.3). It is never a custom bar, and the app does not assume a bottom bar on every screen.

---

## 2. Design System Tokens (*Editorial Paper Planner*)

Calm, tactile linen-bound paper planner aesthetic paired with native iOS 18.0+ SwiftUI precision. Light mode only for v2.0 (Bill can still ask for dark mode); zero muddy drop shadows; hierarchy via warm tonal stepping and `1px` hairline borders.

### 2.1 Surface, Ink & Accent Tokens (WCAG 2.2 AA Verified)

| Token | Hex | Usage | Contrast vs `#FFFFFF` | Contrast vs `#F7F5F0` |
|---|---|---|---|---|
| `bg.canvas` | `#F7F5F0` | Primary warm alabaster paper canvas | — | — |
| `bg.card` | `#FFFFFF` | Elevated cards, inputs, inspector panels | — | — |
| `bg.secondary` | `#EFECE5` | Soft linen inset containers, cascade strip, hinge gutter | — | — |
| `border.hairline` | `#E6E1D8` | `1px` card & list divider borders | — | — |
| `border.hinge` | `#DDD7CC` | `1pt` fold crease, centred in the gutter (`24pt` minimum width or height per §3.1; vertical between side-by-side panes, horizontal between stacked panes) | — | — |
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
| Screen Large Title | `.largeTitle.bold()` two panes; `.title.bold()` one pane | 34pt Bold two panes; 28pt Bold one pane | 41pt / 34pt |
| Pane / Card Headline | `.title2.weight(.semibold)` | 22pt Semibold | 28pt |
| Section Header | `.caption.weight(.semibold)` (uppercase, +0.06em tracking) | 12pt Semibold | 16pt |
| Goal / Task Title | `.body.weight(.medium)` | 17pt Medium | 22pt |
| Body / Notes | `.subheadline` | 15pt Regular | 21pt |
| Breadcrumb / Metadata | `.footnote` | 13pt Regular | 18pt |
| Status & Domain Pills | `.caption.weight(.semibold)` | 12pt Semibold | 16pt |

### 2.5 Spacing, Radii & Elevation

- **Outer Margins:** `20pt` horizontal in one-pane (compact width) layouts, `24pt` outer horizontal on two-pane panes, measured from the safe area. On two-pane layouts, `16pt` between each pane's content and the gutter (vertical gutter beside side-by-side panes; horizontal gutter between stacked panes).
- **Card Padding:** `16pt` internal padding; `12pt` vertical gap between sibling cards; `20pt` between sections.
- **Corner Radii:** Cards & Banners `14pt` continuous (`.rect(cornerRadius: 14, style: .continuous)`); Primary/Secondary Buttons `12pt`; Input Fields `10pt`; Status/Domain Pills `Capsule()`.
- **Elevation:** Zero drop shadows. Use `#FFFFFF` on `#F7F5F0` with `1px` (`1 / displayScale` or `1pt`) `#E6E1D8` hairline border.

---

## 3. Layout Geometry & Fold/Unfold Continuity

### 3.1 Two-Pane Spread (`DisplayPosture.unfolded`)
- Triggered when `horizontalSizeClass == .regular` (plus `#if DEBUG` Fold/Unfold simulator toggle per SAD §1). The rule is about width, not the device, and layout is never driven by orientation; all orientations are supported. On iPhone Duo the inner display is regular width in every orientation; large iPhones in landscape are also regular width (D12). The Rev 2.0 aspect-ratio trigger is removed.
- **Split Proportion, flat display:** `TwoPageSpreadShell` keeps the fixed `50% / 50%` split and the **`24pt` center spine** (`#EFECE5` fill with a centred `1pt` `#DDD7CC` crease). The fold's division region is inactive when the device is fully open, so the spine is a design element there.
  - *Flat display (SAD Rev 2.1 §3):* On a flat display, the 50/50 split is measured across the shell's content width after safe-area insets, including a vertical tab bar, not the full display. The `24pt` spine is centred in that width, so beside a side tab bar it does not line up with the physical fold. That is accepted.
- **Partly open, vertical division** (iOS 27.1+, `GeometryProxy.reservedRegions(kind: .division)`; D10): On a partly folded vertical fold, the gutter is centred on the division `frame` Apple's API returns, with width `max(24pt, frame width)`. Each pane takes the content space on its own side, so the pane beside the tab bar is narrower. 50/50 does not apply.
- **Partly open, horizontal division** (D11, D13): On a partly folded horizontal fold, gutter height is `max(24pt, frame height)`, centred on the division frame. The stacked panes may be unequal. The panes stack above and below the division, separated by the same linen gutter with a centred `1pt` crease, running horizontally. In portrait the inner display keeps horizontal bottom tabs.
- **Geometry (SAD Rev 2.1 §3):** The division frame and the content bounds are read in the shell's own `GeometryProxy` coordinates. No hardcoded bar, display, or fold sizes.
- **Older iOS** (no reserved-region API): the fixed 50/50 split and `24pt` spine are used, measured as on a flat display (see *Flat display* above).
- Two-pane postures never collapse to one column. When a pane's content width is under 320pt, each pane lays out independently. No element spans the gutter, and text insets 20pt from both pane edges. Controls that share a row move to their own row before any text wraps. Text wraps between words. In narrow two-pane, the Today screen caps Dynamic Type at the measured size where every static word fits the pane (currently xxxLarge; Wednesday is 165.83pt at accessibility1 and 139.14pt at xxxLarge). Static copy never breaks inside a word or hyphenates. User-entered text may use system hyphenation when a word doesn't fit the line. A nonzero rollover count lives in the banner instead of the header.
- **Gutter extent:** With a header spanning both panes (Today, D1, D8, D10), the vertical gutter starts at the header's bottom edge and runs to the bottom of the display, behind a bottom tab bar (D8). The canvas runs edge to edge. Nothing in the header crosses the gutter: the glyph, title and date stay in the left pane, and the `Rollover` pill sits at the right pane's trailing edge. At accessibility text sizes the Today header scrolls instead; see *Today header at accessibility text sizes* below.
- **Today on a horizontal fold (D13):** The upper pane holds the Today header (glyph, title, date, and the `Rollover` pill at its trailing edge), then the calendar. The lower pane holds the Rollover banner, Quick-Add, and Today's Goals & Tasks. Each pane scrolls separately, and Quick-Add stays visible above the keyboard. The gutter is centred on the division frame, `max(24pt, frame height)` tall, and spans the full width of the content area, as in D11.
- **Hinge Safety Rule:** Zero text, cards, buttons, or popover anchors may cross the gutter or division, including between stacked panes. Even full-spread sheets (D7 Rollover Review) split their content cleanly across left and right columns around the gutter; on iPhone Duo the system also moves sheets, alerts, and context menus to account for the fold.
- **Per-Tab Spreads:**
  - **Today (D1, D8; D10 partly folded vertical; D13 partly folded horizontal):** Left = Read-only EventKit Apple Calendar timeline (7 AM–8 PM by default, scrollable); Right = Rollover banner (two-pane only, hidden when N is 0; §4.6) + Quick-Add + Today's Goals & Tasks. The Today header shows only the glyph, "Today", the date and the `Rollover` pill; there is no `Day` menu, search or `…` overflow button until those are defined.
    - **Today header spacing (all Today layouts: D1, D2, D8, D9, D10, D13):** `12pt` between the glyph and the text; `12pt` above and below the header row; the glyph is centred vertically on the title and date together; the title and date are stacked with no extra gap, the date in `.subheadline`, `ink.secondary`. Pane content and the vertical gutter both start at the header's bottom edge with no extra gap. These values match duo-planner PR #21. In one-pane layouts (D2, D9) the header's bottom edge is the bottom of the header row; the switcher and content below keep their own spacing. Named difference from the frames (§1): the Today frames draw the header spacing, the date's size and the date's colour slightly differently, so build the values given here.
    - **Today header at accessibility text sizes (`dynamicTypeSize.isAccessibilitySize`, all Today layouts):** the header no longer stays fixed. It becomes the first item inside the first pane's scroll view, above that pane's content, and scrolls away with it, so the header and the content can both be reached in full however short the pane is. At every smaller text size it stays fixed as described above. Same `24pt` / `20pt` margins and `12pt` spacing; nothing is truncated or shrunk. This rule doesn't depend on measured heights.
      - *Horizontal fold (D13):* the upper pane is one scroll view: header, then calendar. The lower pane is unchanged. Neither pane draws over the gutter, and the `16pt` gaps beside the gutter stay.
      - *Side by side (D1, D8, D10):* the header scrolls with the calendar in the left pane, and the right pane starts at the top of the content area. With no fixed header above it, the vertical gutter runs from the top of the display to the bottom.
      - *One pane (D2, D9):* the header and the `Goals & Tasks | Schedule` switcher scroll with the chosen segment's content. Schedule opens at the top here, not scrolled to now, so the switcher stays in view after it is tapped.
      - *`Rollover` pill:* side by side it is the first item in the right pane's scroll view, at its trailing edge. On a horizontal fold and in one pane it takes its own line under the date, aligned with the leading edge.
      - *Opening position:* in two panes the calendar still opens scrolled to now, so the header can start above the visible area; scrolling up reaches it. Without full calendar access, with no events today, or when now is outside the displayed range, the pane opens at the top. VoiceOver keeps the header first in reading order, with its heading trait.
  - **Goals (D3):** Left = Filterable 6-level Strategic Goal Backlog Tree (with timeframe jump pills `All | Life | Year | Qtr | Month | Week | Day`); Right = Live Goal Inspector with Pinned Ancestor Cascade Strip.
  - **Tasks (D5):** Left = Filterable Tasks list (`All | Today | Standalone | Goal-Linked | Doing | Done`) + Quick-Add; Right = Live Task Detail & Optional Goal Link Inspector.
  - **Vision (D6):** Left = Ideal Self / 10-Yr / 5-Yr / 1-Yr Vision + 8 Fixed Domains grid; Right = Periodic Reflections (`Day | Week | Month | Quarter`) editor + append-only history.

### 3.2 Single-Pane Continuity (`DisplayPosture.folded`, compact horizontal size class)
- **Zero State or Scroll Loss:** Selection IDs (`selectedGoalID`, `selectedTaskID`, active draft text, scroll offset) live in shared tab-scoped state above the posture switcher. Folding mid-edit keeps the active inspector pushed on top of the `NavigationStack` with the exact unsaved cursor/draft intact; unfolding expands the tree beside it seamlessly.
- **Today Folded (D2, D9):** Native segmented switcher (`Goals & Tasks | Schedule`) plus a compact `"Next on Apple Calendar (Read-only)"` strip above Quick-Add so the next time block stays visible without leaving the Goals & Tasks list. The switcher is a native segmented control; it opens on `Goals & Tasks` on a fresh launch and keeps the chosen segment across fold/unfold and tab switches. The next-event strip is hidden when no timed event is still to start today (all-day events do not count) or without full calendar access. Without full calendar access, the card for the current access state (§4.5) goes in the Schedule segment. Tapping the strip switches to Schedule. One-pane Today has no Rollover banner; the header shows the 28pt title, and no search or `…` overflow button.
- **Goals Folded (D4):** Tapping a goal pushes the Goal Inspector onto the `NavigationStack` (`‹ Goals`) with the **Pinned Ancestor Cascade Strip** locked directly below the navigation bar.

### 3.3 Navigation Chrome & Zero Stacked Modals
- **Persistent 4-Tab Bar, system placement:** Native iOS 18.0+ `TabView`. The four tabs follow the system's placement (Bill, 2026-12-23); the app does not pin the tab bar to the bottom and does not override vertical presentation. Each tab keeps an icon and a title so the system can present it vertically.
  - **iPhone Duo, vertical side tabs:** outer display in any orientation, and inner display in landscape (flat or partly folded). On the outer display the bar follows the camera side, so in landscape it can be left or right; on the inner display in landscape it is on the right edge. The frames draw it on the right. The frames draw icons only, following Apple's figures; the system decides whether labels are shown. From top to bottom on that side the system places the status bar, toolbar/navigation items, then the tab bar items.
  - **iPhone Duo, horizontal tabs:** inner display in portrait, flat or partly folded (D8, D11, D13). Standard bottom tab bar.
  - **Other iPhones:** the tab bar stays where the system puts it, the horizontal bottom bar (D12).
  - Content is laid out in the safe area beside a vertical bar, so the content area is asymmetric; pane controls stay with the pane they affect. The Today frames (Rev 2.2) have no search or overflow actions; on other screens the frames keep search, overflow and other header actions in the pane headers, while the system may move toolbar items that have icons into the vertical bar above the tabs; that is expected and must not be overridden.
  - Tab order and icons:
  1. `Today` (`calendar.day.timeline.left`)
  2. `Goals` (`list.bullet.indent`)
  3. `Tasks` (`checkmark.square`)
  4. `Vision` (`sparkles`)
- **Zero Stacked Modals:** Goal editing (D3/D4), Task editing & goal linking (D5), and Vision/Reflection editing (D6) happen inline in the live Inspector pane (unfolded) or single-depth `NavigationStack` push (folded). **Rollover Review (D7)** and the **Reminder Lists** picker from Today's Tasks (§4.10.6) each use a single-layer native sheet. **Subtree Cascade Delete** uses a native iOS `confirmationDialog` / `alert`. Never stack a modal on top of another modal.
- **Tap Targets:** Every interactive control (status circles, disclosure chevrons, filter chips, quick-add submit, ancestor crumbs, rollover action buttons) enforces a minimum **`44×44pt`** hit area, including the Today header `Rollover` pill (`.contentShape(Rectangle())` + `.frame(minWidth: 44, minHeight: 44)`).

---

## 4. Component & Interaction Specifications

1. **Inline Title-Only Quick-Add (D1–D5):**
   - Single-line white card (`minHeight: 44pt`) with `+` leading glyph and return/submit button.
   - On Today (D1, D2, D8, D9, D10, D13), Quick-Add creates only a Day goal for today (default `To Do`), and submits with a filled `Add` button in every layout. Until the Tasks tab is built, its placeholder reads "Add today's goal…". The Tasks tab build brings back "Add today's goal or task…" with a visible way to choose, designed then.
   - On the Goals and Tasks tabs (D3–D5), pressing Return creates the Goal (default `To Do`, current timeframe) or Task (default `To Do`, `goal_id = nil`) immediately and selects it in the Inspector if unfolded — zero modal interruption.
   - When adding a **Child Goal** inside the Goal Inspector (D3/D4), the new child automatically inherits the root-locked `domain` and pre-fills `description`, `motivation`, and `tags` from its parent as editable defaults.
2. **Pinned Ancestor Cascade Strip (D3, D4):**
   - Sticky `#EFECE5` bar locked at the top of the Goal Inspector (`minHeight: 44pt`), horizontally scrollable with `›` chevrons (`Life: Thriving Health › Year: Half Marathon › Q1: Build Aerobic Base`).
   - Tapping any ancestor crumb immediately navigates the Inspector to that ancestor goal without losing tree context.
3. **Live Recursive Progress Rollup & Parent-Done Prompt (D1–D4):**
   - Formula: `doneCount / activeCount` where `activeCount = count(status in [To Do, Doing, Done])` across the recursive subtree. `Cancelled` goals are excluded from both numerator and denominator and annotated subtly (`1 cancelled excluded`).
   - Progress bar: `6pt` height capsule track (`#E6E1D8`), `#1D4ED8` active fill (`#15803D` when `100%`).
   - **Parent-Done Prompt (D4):** When the user marks the last remaining `To Do` or `Doing` child as `Done`, show an inline green banner inside the parent Goal Inspector (and toast/banner on Today if triggered there): `"All steps complete. Mark parent done?"` with `Mark Done` and `Not Yet` buttons (44pt height).
   - **Interim (until the Goals tab build):** The parent-done prompt arrives with the Goals tab build and must also appear on Today when the last sub-goal is finished there. Until then the parent stays open and is never marked done automatically.
4. **4-State Status Control & Segmented Control:**
   - **Lists:** On Today, goal rows and task rows sit in one grouped white card per section, with `1px` `#E6E1D8` hairline dividers between rows, in every layout (D1, D2, D8, D9, D10, D13).
   - In list rows: the leading status circle is the only status control (no status pill in rows; the domain pill stays). Symbols follow §2.3 (`circle`, `circle.lefthalf.filled` for Doing, `checkmark.circle.fill`, `minus.circle`). A tap marks the item `Done`; a tap on a `Done` or `Cancelled` item returns it to `To Do`. Touch and hold opens a native `Menu` with all four statuses (`Menu` with `primaryAction`). The control has a `44×44pt` hit area. VoiceOver reads the status and offers the four status actions.
   - **Narrow two-pane goal rows:** the title sits first, at the full row width. The status circle starts the meta row under the title, then the domain pill, then the progress bar and percent. If that meta row does not fit, the pill wraps to its own line and the circle stays first. The circle keeps its `44×44pt` hit area, and its visible circle aligns with the meta-row text. VoiceOver order is title, status, domain, progress. One-pane and wide postures keep the circle beside the title's first line.
   - **Goal rows on Today (interim, until the Goals tab build):** Tapping a goal's row does nothing until the Goals tab and its detail view are built, then opens that goal. Until then the row must not look tappable: no chevron, no selected or pressed fill, and nothing suggesting the row opens. Only the status circle is interactive, and it keeps the tap and touch-and-hold behaviour above. VoiceOver does not offer `Inspect Goal` on Today until then. Until the inspector exists, touch and hold (or the VoiceOver status actions) is the only route to `Doing` and `Cancelled` on Today.
   - **Task rows on Today (interim, read-only until the Tasks tab build):** Superseded for MVP1 by §4.10.
   - In Inspector panes: native 4-segment control (`To Do | Doing | Done | Cancelled`).
5. **EventKit Read-Only Apple Calendar (D1, D2, D8, D9, D10, D13):**
   - Strictly read-only (`EKEventStore`). Displays time-blocks with a solid left bar in the calendar's own colour and a 12% fill of that colour over white, with no domain label; block text uses `ink.primary` and `ink.secondary`. Plus a `#1D4ED8` current-time indicator line. The current-time line is drawn behind event blocks, and the blocks are opaque (the 12% tint composited on white), so the line shows only outside blocks and never crosses event text. VoiceOver includes the calendar name.
   - In narrow two-pane only, the calendar has no side hour gutter. Each hour label sits in a band just above its gridline, leading-aligned, in `.caption` and `ink.tertiary`. The labels take no horizontal width, so event blocks span the full card. When an event block covers an hour's label band, that label is hidden and the block's start time stands in for it. The block shows the start time first, on one line, in `.caption` semibold, never truncated, then the title on up to 2 lines with tail truncation. The last visible title line tail-truncates with an ellipsis; hyphenation applies only to breaks above it. When growing the block would collide with the next event, the block shows time only and its VoiceOver label carries the full title. The block's minimum height fits the time plus one title line, and the block stays clipped inside the card. One-pane and wide two-pane keep the side hour gutter.
   - All-day events appear in an all-day row at the top of the timeline, scrolling with it, hidden when there are none. The timeline defaults to 7 AM–8 PM and extends to the whole hours that fit events outside that range. Events crossing midnight are clipped to today. Hours have equal heights in the app; the Today frames (D1, D8, D10, D13) compress some hours (later afternoon hours, and hours holding an event) to fit the frame. Today opens scrolled to now; the now-line is hidden when now is outside the displayed range. It opens at the top instead, at every text size, when now is outside the displayed range or there are no events today (see *Calendar access states*). In one pane at accessibility text sizes it always opens at the top (§3.1).
   - **Calendar access states.** Without full access, a calm inline card takes the timeline's place in the calendar pane (in one pane, in the Schedule segment). It never blocks Goals & Tasks. The card is `#FFFFFF` with body text in `ink.secondary` and a `.headline` title in `ink.primary`, and it follows the pane's own margins.
     - *Never asked:* title "See today's events here", text "Your calendar is read-only here. Nothing in it is changed.", button `Connect Calendar`. Tapping it shows the iOS permission prompt. **Pending Bill:** whether iOS should also ask automatically the first time Today opens. Until he answers, the prompt appears only when the button is tapped.
     - *Denied, or write-only access:* title "Calendar access is off", text "To see today's events, allow full access to Calendars in Settings.", button `Open Settings`.
     - *Restricted on the device:* title "Calendar isn't available", text "Calendar access is restricted on this device." No button or link.
     - *Full access, no events today:* no card. The normal empty timeline shows, with the line "No events today" (`.footnote`, `ink.secondary`) in the all-day row's place. The timeline opens at the top in this case, so the line is visible. An all-day event counts as an event.
     - The state is checked again whenever the app becomes active, so returning from Settings updates the pane without a relaunch.
6. **Rollover Review (D7):**
   - Auto-rolls unfinished (`To Do` / `Doing`) past-due Day goals to Today on day open and surfaces the compact `Rollover` pill in the Today header, always shown once the review sheet is built (until then, see the interim rule below), plus a subtle amber banner in two-pane layouts only. N is the number of goals still to review, defined at the end of this section. When N is above 0, the pill reads `Rollover (N)` with fill `#FEF3C7`, border `#FDE68A`, text `ink.primary`, and no blue dot. When N is 0, it reads `Rollover` with `bg.secondary` fill and `ink.secondary` text. The banner uses the same amber (`#FEF3C7` fill, `#FDE68A` border) and is hidden when N is 0. The banner reads "N unfinished goals rolled over" ("1 unfinished goal rolled over"), and the text wraps rather than truncating.
   - Also exposes a `"Run Manual Rollover Check"` control inside D7.
   - Each listed goal offers three 44pt one-tap choices: `Keep Today`, `Tomorrow`, or `Cancel Goal` (with calm note that `Cancelled` is excluded from progress rollups). `Cancel Goal` is named so it can't be confused with the sheet's top `Cancel`. Each goal starts on `Keep Today`, so `Apply` or `Done` covers every listed goal.
   - **What the sheet lists:** the unfinished goals that rolled over to today automatically and haven't been reviewed yet. A goal moved to `Tomorrow` counts as planned for that day, so it isn't listed the next morning unless it goes unfinished past that day.
   - **Choices are held in the sheet until `Apply`.** Top `Done` does the same as `Apply`, so choices are never silently lost. Top `Cancel` discards the choices, and the goals stay on today. Swiping the sheet closed is the same as top `Cancel`: the choices are discarded with no confirmation prompt, the goals stay on today and still count as unreviewed.
   - `Keep All Today` overrides choices already made in the sheet, keeps every listed goal on today, marks them all reviewed and closes the sheet.
   - A manual check (`Run Manual Rollover Check`) adds any newly found goals to the list and keeps choices already made.
   - **Empty state,** reached from the quiet `Rollover` pill: "Nothing to review", the `Run Manual Rollover Check` control and `Done` only. `Keep All Today`, the summary, `Apply` and the top `Cancel` are hidden.
   - **Sub-goals on the list:** When a goal and its direct sub-goal are both listed, the sub-goal follows its parent between `Keep Today` and `Tomorrow`, updating as the user taps, until the user taps any choice on the sub-goal, even the one already selected. From then on it is the user's own choice and stops following. Following passes down level by level through untouched sub-goals and stops at one with its own choice.
   - **Split days (settled; the Pending Bill gate is retired).** Bill locked 2026-12-27: "Yes, a goal and its sub-goal can be on different days after a rollover review and stay linked." Source: SAD Rev 2.2 §4, ADR-13. A sub-goal may sit on a different day from its parent after a rollover review, and both stay linked and editable. The three choice buttons, `Keep All Today`, `Apply`, and the sub-goal rules, captions and announcements in this section may be built.
   - **Pill and banner (interim, until the review sheet is built):** they give information only, and nothing opens. Where this differs from the pill and banner described above, this rule applies until then.
     - *Pill's place in the header, every layout:* plain text `Rollover (N)`, `.subheadline`, `ink.secondary`, with no capsule, fill, border, chevron or pressed state. It is hidden when N is 0. Its position rules are the pill's, including at accessibility text sizes (§3.1).
     - *Banner, two panes:* same amber look and copy as above, without the `Review` button. The text uses the full width.
     - *VoiceOver:* both are static text with no button trait and no actions. The header text reads "N unfinished goals rolled over" ("1 unfinished goal rolled over").
     - N drops when a listed goal is marked `Done` or `Cancelled` from its status circle, because it is then no longer unfinished.
   - **Once the review sheet is built,** the pill and the banner's `Review` button both open D7. Each has a `44×44pt` hit area.
   - `Cancel Goal` on a parent doesn't spread. An untouched sub-goal shows `Keep Today`, and follows again if the parent goes back to `Keep Today` or `Tomorrow`.
   - **Showing the parent:** the sub-goal's card sits directly under its parent's card, indented `16pt` on the leading side (one step only, however deep). Its context line reads "Sub-goal of <parent title>" with the `arrow.turn.down.right` symbol, replacing the usual goal path; it wraps rather than truncates. If the parent isn't on the list, there is no indent, the usual path shows, and the goal starts on `Keep Today` like any other.
   - **Following versus own choice:** the selected button looks the same in both cases, because the outcome is the same. A caption line under the three buttons tells them apart, `.footnote`, `ink.secondary`, always present on listed sub-goals so nothing shifts when it changes: "Following parent goal", or "Your choice", or, when the parent is set to `Cancel Goal` and the sub-goal is untouched, "Not cancelled with its parent".
   - **Selected choice style,** for all three buttons on every goal: `accent.primary` fill with white text and a leading `checkmark`, plus the selected accessibility trait. Unselected: `bg.card` fill, hairline border, `ink.primary` text.
   - **VoiceOver:** focus stays on the tapped button and its selected state is read first. Then one announcement for all affected untouched sub-goals, counting every level: "1 sub-goal also moves to Tomorrow." / "2 sub-goals also move to Tomorrow."; "1 sub-goal also stays on today." / "2 sub-goals also stay on today."; for `Cancel Goal`: "1 sub-goal stays on today and isn't cancelled." / "N sub-goals stay on today and aren't cancelled." The cancel announcement is posted only when a listed sub-goal follows its parent and so stays on today. No announcement when there are no untouched sub-goals. A sub-goal's card label includes "sub-goal of <parent title>" and the caption text. Mugatu · UXD ruled the cancel follow announcement on 2026-12-29 at 1:04 PM CT.
   - **Frame D7** shows the sheet after choices were made: "Draft v2.0 milestone brief" is on `Tomorrow`, its sub-goal "Collect reviewer comments" sits indented beneath it on `Tomorrow` with "Following parent goal", and "Call bike shop about tune-up" is on `Keep Today`. The summary reads 1 / 2 / 0.
   - **Sheet chrome (Rev 2.4).** Native `.sheet`. Title `Rollover Review`, centred, semibold, `ink.primary`. Leading toolbar `Cancel`: plain text, `accent.primary`, not a filled button. Trailing toolbar `Done`: plain text, `accent.primary`, semibold, not a filled button. Top `Done` applies, same as the bottom button. Named difference from D7 (§1): D7 draws `Done` as a filled `#1D4ED8` rounded rectangle; build the native toolbar text button.
     - Header card, fill `bg.secondary` `#EFECE5`, 14pt continuous corners, 16pt padding: leading `clock.arrow.circlepath` in `ink.secondary`, title `N Unfinished Day Goals` (`1 Unfinished Day Goal` when N is 1), semibold, `ink.primary`; subtitle `Auto-rolled to Today on day open · Manual rollover ready anytime`, `.footnote`, `ink.secondary`. `Keep All Today` is a secondary button: fill `accent.tint` `#EFF6FF`, text `accent.primary`, `.subheadline.weight(.semibold)`, 12pt radius, minimum height 44pt. On the two-column sheet it sits at the trailing edge of the header card. In the single column, if it does not fit beside the title, it takes its own full-width row under the subtitle (D14). On D15 it stays trailing, beside the title.
     - Section labels, `.caption.weight(.semibold)`, uppercase, `ink.secondary`: `UNFINISHED PAST-DUE GOALS` with trailing `N items` (`1 item` when N is 1); `ROLLOVER SUMMARY` with trailing `Rollup Impact`.
     - Summary rows, label leading, count trailing, hairline between rows: `Keeping for Today`, `Moving to Tomorrow`, `Marking Cancelled`. Count copy: `1 goal` when the count is 1, otherwise `N goals` (including `0 goals`). Leading dots as on D7: `accent.primary` for Keeping for Today, `ink.primary` for Moving to Tomorrow, `ink.tertiary` for Marking Cancelled.
     - Cancelled rollup note, `.subheadline`, `ink.secondary`, leading leaf symbol hidden from VoiceOver: `Cancelled goals stay in your history but are excluded from active progress rollups — dropping what no longer matters never penalizes your parent goals.`
     - `Run Manual Rollover Check` row: leading sync symbol, title `.body.weight(.semibold)` `ink.primary`, subtitle `Last checked: Today at <time>` in `.footnote` `ink.secondary`, trailing `chevron.right` in `ink.tertiary`. Minimum height 44pt.
     - Bottom primary button, full width of its column: `Apply Rollover Decisions (N)`, fill `accent.primary`, white text, semibold, 12pt radius, minimum height 44pt. The number is the count of listed goals.
     - Sheet margins: `20pt` horizontal in the single column (one pane and horizontal fold); `24pt` outer horizontal on the two-column sheet, and `16pt` between each column's content and the vertical gutter. Cards use 16pt padding and a 12pt gap between sibling cards. The toolbar stays pinned. The column scrolls beneath it. The bottom `Apply Rollover Decisions (N)` scrolls with the content; it is not a separate sticky bar.
   - **One pane (D14; compact width, D2/D9, about 390–466pt).** Native sheet, `.presentationDetents([.large])`. One scrolling column, in this order: header card with `Keep All Today`, `UNFINISHED PAST-DUE GOALS`, the goal cards (a listed sub-goal directly under its parent, indented 16pt), `ROLLOVER SUMMARY`, the summary card, the cancelled note, `Run Manual Rollover Check`, then `Apply Rollover Decisions (N)`. The three choice buttons stay in one row at default text sizes; each label stays on one line. At accessibility text sizes the three buttons stack vertically, full width, and no text is truncated or shrunk.
   - **Horizontal fold (D15).** Do not use the two-column split: left and right columns would cross the horizontal gutter. The sheet uses the same single column and order as one pane, placed in the lower pane, below the horizontal gutter. Nothing in the sheet crosses the gutter. The upper pane shows the dimmed Today. The sheet scrolls inside the lower pane. If the system moves the sheet onto one side of the fold, the single column fills that sheet. Margins `20pt`. Named differences from D15 (§1): the frame is drawn at a narrow portrait width, not the inner-portrait width; its summary rows omit the leading dots; its `Run Manual Rollover Check` row draws the title in `accent.primary` with a trailing refresh symbol instead of the leading sync symbol and trailing chevron; its sub-goal context line omits `arrow.turn.down.right`. Build D7's row, dots, and context-line symbol.
   - **Side-by-side two panes (D7), including inner portrait and a vertical fold.** The sheet splits into two columns around the vertical gutter, as D7 draws: left column is the header card and the goal list; right column is the summary, the cancelled note, `Run Manual Rollover Check`, and `Apply Rollover Decisions (N)`.
   - **Empty state,** reached from the quiet `Rollover` pill: toolbar title `Rollover Review` and trailing `Done` only. No top `Cancel`. Body: `Nothing to review` (semibold, `ink.primary`, centred), then the `Run Manual Rollover Check` row. `Keep All Today`, the summary, the cancelled note, and `Apply Rollover Decisions (N)` are hidden. `Done` closes the sheet. Same margins as the layout it opens in. One column in every posture.
   - **Banner `Review` button (D1, D13).** Copy is exactly `Review`. Fill `#FFFFFF`, `1px` border `border.hairline` `#E6E1D8`, 12pt radius, label `.subheadline.weight(.semibold)` in `accent.primary` `#1D4ED8`, minimum hit area `44×44pt`. It sits at the trailing edge of the amber banner, inside the banner's 16pt padding. Named difference from D1 and D13 (§1): the drawn button edge is a cooler grey than `#E6E1D8`; use the hairline token.
   - **Pill VoiceOver, once the sheet is built.** The pill is a button. When N is 0, the quiet pill's label is `Rollover`, with the button trait, and the hint is `Opens Rollover Review.` When N is 1, the label is `Rollover (1)`, hint `1 unfinished goal rolled over. Opens Rollover Review.` When N is greater than 1, the label is `Rollover (N)`, hint `N unfinished goals rolled over. Opens Rollover Review.` The banner text stays `N unfinished goals rolled over` / `1 unfinished goal rolled over`; its `Review` button label is `Review`, hint `Opens Rollover Review.`
   - **N in `Rollover (N)` and the banner** is the count of goals on that list. Reviewed goals leave the list and the count for the rest of that day, including after the app is reopened.
7. **Subtree Cascade Delete Confirmation (D3, D4):**
   - Tapping `Delete Subtree (N descendants)…` opens a native iOS destructive alert stating the exact descendant count: `"Delete '<Title>' and its N descendant goals? This removes them from this device and iCloud."` with `Delete Subtree` (destructive) and `Cancel`.
8. **Tasks Optional Goal Link (D5):**
   - Tasks default to `Standalone` (`goal_id == nil`).
   - Inspector displays an `Optional Goal Link` card showing the linked goal's domain pill and ancestor cascade path, with inline `Change Goal` (inline searchable goal picker list inside the inspector, not a stacked modal) and `Unlink` actions.
9. **Vision & Append-Only Periodic Reflections (D6):**
   - Left pane switches cleanly between `Ideal Self` (`Success`, `Principles`, `Non-Negotiables`, `Regrets to Avoid`) and `10-Yr | 5-Yr | 1-Yr` (`Vision`, `Gaps`, `Next Steps`), plus the 2×4 `8 Life Domains` overview grid.
   - Right pane switches between `Day | Week | Month | Quarter` reflection editors (`Wins` + `Improvements`). Saving appends an immutable dated entry to `Reflection History (Append-Only)`.

## 4.10 Reminders on Today's Tasks (MVP1)

Today's Tasks shows Apple Reminders from the lists the user picks: unfinished overdue reminders first, then reminders due today, with two-way check-off. The planner keeps no copy of reminders (PRD §4, §8). MVP1 writes nothing into a reminder except the completed flag (PRD §7, SAD Flow 8.7). Reminders never roll over (SAD Flow 8.6).

### 4.10.1 Placement and card anatomy

- **Where:** Today's Tasks sits below Today's Goals, in the right pane in side-by-side two-pane layouts and in the `Goals & Tasks` segment in one pane. Same position as today.
- **Section label:** `TODAY'S TASKS`, uppercase caption semibold, `ink.secondary`. The trailing `View only` label is removed.
- **`Lists` action:** once at least one list is chosen (populated and empty states), a trailing text button `Lists` in `accent.primary` `#1D4ED8`, no chevron, 44×44pt hit area. It opens the Reminder Lists picker sheet (§4.10.6). At accessibility sizes, and in narrow two-pane when it doesn't fit beside the label, `Lists` moves to its own line under `TODAY'S TASKS`, leading aligned (same stacking rule as other section labels).
- **Groups:** two groups, each with a small uppercase caption label in `ink.secondary` and its own grouped white card (`#FFFFFF`, 1px `#E6E1D8` hairline, 14pt continuous corners, 16pt padding, hairline dividers between rows):
  1. `OVERDUE` — unfinished reminders whose due date is before today, plus overdue reminders completed today. Always on top.
  2. `DUE TODAY` — reminders due today, including ones completed today.
  A group with no rows is hidden, label included. **Order inside each group** (SAD §4 Reminder grouping; PR #41 `ReminderDayGrouping.swift`): earlier due day first; within a day, all-day reminders first, then timed reminders by due moment ascending; then title (localized standard comparison); then id. Checking or unchecking a reminder doesn't change its position.
- **Row:** leading check-off circle, then the reminder title (`.body.weight(.medium)`, `ink.primary`), then an optional metadata line (`.footnote`, `ink.secondary`):
  - Overdue, with a due time or not: the due date, e.g. `Mon, Dec 28`.
  - Due today with a time: the time, e.g. `5:00 PM`, monospaced digits.
  - Due today with no time: no metadata line.
  - Completed today: `Completed` in Due today; in Overdue, keep the due date, e.g. `Dec 26`. The ticked circle shows completion.
  No chevron, no pressed fill on the row. MVP1 can't edit reminders, so only the check-off circle is interactive.
- **Check-off circle:** 44×44pt hit area. Not complete: `circle` outline, `ink.secondary` stroke. Complete: `checkmark.circle.fill`, fill `#15803D` (Done token, §2.3) with a white check.

### 4.10.2 States

| State | Card content | Frame |
|---|---|---|
| Not connected (permission not asked) | Title "See today's reminders here" (`.headline`, `ink.primary`). Body "Show reminders from the lists you choose, and check them off here." (`ink.secondary`). Filled `#1D4ED8` button `Connect Reminders`, white label, 44pt tall, 12pt corners, full content width. Tapping it shows the iOS permission prompt; the prompt is never shown automatically (SAD §7). | R5, R6b, R7 |
| Denied | Title "Reminders access is off". Body "To see today's reminders, allow access to Reminders in Settings." Button `Open Settings` (SAD §7). | R8 |
| Restricted | Title "Reminders isn't available". Body "Reminders access is restricted on this device." No button or link (SAD §7). | R9 |
| Access granted, no lists chosen (or no chosen list still exists) | Title "Choose your lists". Body "Pick which Reminders lists show up here." Button `Choose lists`, which opens the picker sheet. Nothing is fetched in this state (SAD Flow 8.2, 8.3). | R10 |
| Lists chosen, nothing overdue or due today, nothing completed today | `Lists` action shown. One white card: "Nothing due today." (`.body`, `ink.secondary`). | R11 |
| Populated | `OVERDUE` then `DUE TODAY`, completed-today rows ticked in place. | R1e, R2d, R3e, R4d |
| Check-off failed | The tick rolls back and the toast "Couldn't update your reminder." appears (§4.10.4). | R12e |

State cards reuse the calendar access card style (§4.5): white card, `.headline` title in `ink.primary`, body in `ink.secondary`, pane margins. The state is rechecked whenever the app becomes active, so returning from Settings updates the card without a relaunch (same as §4.5). Goals are never blocked by any Reminders state.

### 4.10.3 Check-off, both directions

- Tapping the circle on an incomplete reminder marks it complete. The tick shows immediately; `isCompleted` is written through EventKit (SAD Flow 8.4).
- Tapping the circle on a completed reminder marks it not complete. Same immediate feedback, symmetric (SAD Flow 8.4).
- **Completed today:** a reminder completed today stays visible in its original group and position, ticked, and can be unchecked until the day changes (SAD §4 Reminder grouping; PR #41). An overdue reminder completed today stays in `OVERDUE` and does not move to `DUE TODAY`. It leaves at the next day change (midnight reload, SAD Flow 8.5). Title has no strikethrough.
- While a write is in flight, further taps on that circle are ignored until it finishes. An in-flight write wins over a reload (SAD Flow 8.5).
- Delight: `sensoryFeedback(.success)` when a reminder becomes complete, `.selection` when it becomes incomplete (matches §5.2).

### 4.10.4 Error toast

- Copy: "Couldn't update your reminder." (SAD Flow 8.4). Shown when a check or un-check fails, after the tick rolls back.
- Look: white card, 1px `#E6E1D8` hairline, 14pt continuous corners, no shadow. Leading `exclamationmark.circle` in `semantic.destructive` `#BA1A1A` (icon only; the text stays `ink.secondary`, matching the inline error-copy rule). Text `.subheadline`, wraps between words.
- Position: bottom of the screen, 16pt above the bottom safe area, horizontally centred in the content area, clear of the trailing tab rail and status bar. In two-pane it is centred in the pane that holds Today's Tasks and never crosses the gutter.
- Duration: 4 seconds (accepted), then fades out. Reduce Motion: appears and disappears without sliding. A new failure replaces the current toast and restarts the timer. Tapping the toast dismisses it.
- VoiceOver: posted as an announcement with the same text when it appears.

### 4.10.5 Narrow two-pane and Dynamic Type (§3.1 applies)

- Narrow two-pane keeps two panes. Nothing crosses the gutter; 20pt insets from both pane edges; content keeps trailing clearance from the status bar and the floating tab rail.
- Dynamic Type on the Today screen in narrow two-pane is capped at xxxLarge (§3.1).
- Static copy (section label, `Lists`, group labels, state titles, body, buttons, toast) wraps between words, never inside a word, and never hyphenates.
- Reminder titles and list names are user-entered: they wrap between words first. System hyphenation is allowed for user-entered text only (§3.1). Static copy never hyphenates.
- Rows: the circle stays leading, centred on the title's first line. Title and metadata stack. At accessibility sizes in one pane, rows grow taller; nothing truncates.
- Narrow two-pane reminder rows match goal rows: the title sits first at the full row width, then a meta row with the 44×44 check circle and the metadata. If the metadata does not fit beside the circle, it wraps onto its own line below, leading-aligned. Metadata never hyphenates, and a time such as `5:00 PM` stays one unbreakable unit. One-pane and wide layouts keep the circle beside the title.
- State-card buttons span the card's content width; their labels wrap between words rather than truncating.

### 4.10.6 Reminder Lists picker

- **Where it lives (design decision):** a single-layer native sheet opened from Today's Tasks, from the `Choose lists` button and from the `Lists` action. The same picker is pushed onto the navigation stack from Settings → Reminders. It is never stacked on another modal (§3.3).
- **Navigation bar:** title `Reminder Lists`. Sheet: trailing `Done`. Pushed from Settings: leading back button `‹ Reminders` (or the Settings title) and trailing `Done`. `Done` is a native toolbar text button in `#1D4ED8`.
- **Helper text** under the bar (in narrow two-pane, under the body heading), `.subheadline`, `ink.secondary`: "Choose which lists show in Today's Tasks."
- **Rows:** one grouped white card, hairline dividers. Each row, minimum 44pt: the list's own colour as a 10pt dot (decorative), the list name (`.body`, `ink.primary`), and a trailing `checkmark` in `#1D4ED8` when selected. Multi-select; tapping a row toggles it. List order follows Reminders.
- **Footer** under the card, `.footnote`, `ink.secondary`: "Your lists stay in Reminders. Duo Planner only reads the lists you choose."
- **Saving:** each toggle is saved on the device right away (device-local chosen list ids, SAD §7 / ADR-15). `Done`, swiping the sheet down, and going back all keep the current selection. There is no Cancel.
- **No lists in Reminders:** centred text "No lists in Reminders" (`.headline`, `ink.primary`) and "Create a list in the Reminders app, then come back here." (`ink.secondary`). `Done` stays available.
- **Two-pane:** the sheet stays inside one pane and never spans the gutter (§3.1 hinge safety). In narrow two-pane the title `Reminder Lists` is a leading-aligned large heading at the top of the sheet body, split between words onto two lines (`Reminder` / `Lists`), and the navigation bar holds only `Done` at its trailing side (R14d). `Done` stays fully visible inside the sheet's safe area.
- **AX:** rows grow; list names wrap between words; title, helper and footer wrap; nothing truncates.
- **Picker chrome (Mugatu, #43 review):** one way out per presentation. Sheet from Today: trailing `Done` only. Pushed from Settings: leading system back only, no `Done`. Hide the helper line "Choose which lists show in Today's Tasks." in the denied and failed states. Put the "No lists in Reminders" empty state in the same white hairline card as the failed and denied states.

### 4.10.7 VoiceOver

- Section label `TODAY'S TASKS`: heading trait.
- `Lists`: label `Lists`, button trait, hint `Chooses which Reminders lists show here.`
- Group labels `OVERDUE` and `DUE TODAY`: heading trait.
- Incomplete row: `"<Title>, reminder, overdue, due <date>"` or `"<Title>, reminder, due today, <time>"` (omit the time when there is none).
- Completed row: `"<Title>, reminder, completed"`.
- Check-off circle is its own element with the button trait. Not complete: label `"Mark <Title> complete"`. Complete: label `"Mark <Title> not complete"`.
- State cards: title and body read as static text; the button reads its label (`Connect Reminders`, `Open Settings`, `Choose lists`) with the button trait.
- Picker row: `"<List name>"`, button trait, value `Selected` / `Not selected`. The colour dot is hidden from VoiceOver. `Done`: label `Done`, hint `Closes Reminder Lists.`

### 4.10.8 Stitch frames

| ID | State | Posture | Stitch Screen ID | Preview |
|---|---|---|---|---|
| R1e | Populated: Overdue, Due today, completed today ticked | One pane | `f0be3ea077d7450fbcf7a06a542d1c14` | `reminders-shots/R1e_f0be3ea077d7450fbcf7a06a542d1c14.png` |
| R2d | Populated | Narrow two-pane | `8f079f1cc9c34292b3fd29530e2489a7` | `reminders-shots/R2d_8f079f1cc9c34292b3fd29530e2489a7.png` |
| R3e | Populated, accessibility size, scrolled to Today's Tasks | One pane, AX | `efaf7aaa64bf4c078cc5a3299451fd60` | `reminders-shots/R3e_efaf7aaa64bf4c078cc5a3299451fd60.png` |
| R4d | Populated, xxxLarge | Narrow two-pane, large text | `9b38fe6529824148a701422328748c4d` | `reminders-shots/R4d_9b38fe6529824148a701422328748c4d.png` |
| R5 | Not connected | One pane | `52a235c9b4b54753aaba6161e1fb095c` | `reminders-shots/R5_52a235c9b4b54753aaba6161e1fb095c.png` |
| R6b | Not connected | Narrow two-pane | `4d45eb4bd1df4250ba716c52ea198bb4` | `reminders-shots/R6b_4d45eb4bd1df4250ba716c52ea198bb4.png` |
| R7 | Not connected, accessibility size | One pane, AX | `889bb2bc6e354c98bf8a6f6dea420d9d` | `reminders-shots/R7_889bb2bc6e354c98bf8a6f6dea420d9d.png` |
| R8 | Denied, Open Settings | One pane | `45656ec237f84682ba46eff3a10c284a` | `reminders-shots/R8_45656ec237f84682ba46eff3a10c284a.png` |
| R9 | Restricted | One pane | `c2dfba8bed844dfda77a31815794cd96` | `reminders-shots/R9_c2dfba8bed844dfda77a31815794cd96.png` |
| R10 | Choose lists | One pane | `303f5da75321470f8617744ad5c6ce3c` | `reminders-shots/R10_303f5da75321470f8617744ad5c6ce3c.png` |
| R11 | Empty | One pane | `fb3054392cac41b8bc25027098db3fea` | `reminders-shots/R11_fb3054392cac41b8bc25027098db3fea.png` |
| R12e | Error toast | One pane | `48d39aaa8e3443ca9deff951b93ac418` | `reminders-shots/R12e_48d39aaa8e3443ca9deff951b93ac418.png` |
| R13b | Reminder Lists sheet | One pane | `6136cbc8f3cc4a039b1ccf3140491ca7` | `reminders-shots/R13b_6136cbc8f3cc4a039b1ccf3140491ca7.png` |
| R14d | Reminder Lists sheet | Narrow two-pane | `107076b2622e49e1837e231f93af7ca4` | `reminders-shots/R14d_107076b2622e49e1837e231f93af7ca4.png` |
| R15 | Reminder Lists sheet, accessibility size | One pane, AX | `b7c4ab94c68c45aeb297311e1df8b86a` | `reminders-shots/R15_b7c4ab94c68c45aeb297311e1df8b86a.png` |

**Named differences from the frames (§1 rule: this document wins until the frame is corrected):**
- R2d, R4d and R14d are drawn in the middle of a larger preview canvas. Only the device frame is the design.
- R2d draws the completed "Completed" metadata in green. Build metadata in `ink.secondary`.
- R15: the tab rail shows beside the sheet. A modal sheet covers the rail; don't draw the rail over the sheet.
- R3e and R7 draw large text, but not a full accessibility size. Build the real Dynamic Type sizes.
- Some frames draw other dates behind the sheets. The date is the current day.

Superseded explorations, not for build: R2 `1fd785236065452689f2377d2d0a3833`, R2 edit `1fb3118119e347b594e0408e16b356c4`, R3 `6fba884928164c799017b0210692420f` (cut off at OVERDUE), R4 `c4e41be7dd2b43fea7e81b23236f7be6`, R6 `a8e67668da13419aa8df8539be3745a9`, R6 edit `5b64a74c1e7447cba5aff8f5116a362a`, R13 `33324e03311b4815a2725949692c45cf`, R14 `31a1dfd589a54bbbb41db35ac3bb922c`, R14 edit `750c601b1b954301933255d00e53ac49`, R1 `9741e5ff0b7f4b2fafaf5b75ef5ee5ce`, R2b `0a40e5376430481285312186f693c7ac`, R3b `a36f86a530f74bf38748cb8ccb56084d`, R4b `cad9e4eb24174dde89ea210565fce83b`, R12 `b6b85316ede3437e9b416cd134cb475f`, R14b `cdaf790bfeca41adafd7caa9df657ec3`.

---

## 4.11 Goals tab (MVP1)

Light mode only. Existing tokens (§2), 44×44pt targets (§3.3), and the §3.1 narrow two-pane rules apply: panes under 320pt inset text 20pt, controls that share a row move to their own row before text wraps, static copy never breaks inside a word or hyphenates, and Dynamic Type in narrow two-pane is capped at xxxLarge.

### 4.11.1 Left pane controls (D3, D11, D12)

Stays:
- Pane title `Goals` (`.largeTitle.bold()` two panes, `.title.bold()` one pane). Named difference: the frames read "Goals · Strategic Backlog".
- Timeframe pills `All | Life | Year | Qtr | Month | Week | Day`. They stay.
- Quick-Add (§4.1), placeholder `Add goal…`, leading `+`.
- The tree card.

Goes (MVP1 out of scope or undefined):
- Search field.
- `All 8 Domains` and `Active` filter menus.
- The `…` "Tree options" button (no action is defined for it).
- `Spread: Week 51 ›` in the inspector header.
- Domain pills on rows and in the inspector.

**What the pills do.** They are timeframe jumps (SAD §3: "Timeframe jumps move into the Goals tab"). They do not filter. The D3 prototype script hides rows of other levels; that is not the build.
- `All` scrolls the tree to the top.
- A level pill scrolls the tree so the first goal of that level is at the top. Nothing is hidden, and the selection does not change.
- If no goal has that level, the tree does not move and VoiceOver announces `No <Level> goals.` (for `Qtr`, `No Quarter goals.`).
- The selected pill also sets the level of a new root goal made with Quick-Add (§4.11.5).
- Style as D3: selected fill `accent.primary` with white text; unselected `bg.secondary` fill, `ink.secondary` text. Each pill is at least 44pt tall with a 44pt hit area (the frames draw 36px; build 44pt).
- Layout: one row that scrolls horizontally when the pills don't fit. In narrow two-pane the pills wrap onto more rows instead, so no pill is clipped (G2b).
- VoiceOver: each pill is a button with the selected trait when chosen. Labels `All`, `Life`, `Year`, `Quarter`, `Month`, `Week`, `Day`. Hints: `Scrolls to the top of the goals.` and `Scrolls to the first <Level> goal.`

### 4.11.2 Tree rows

The tree is a depth-first outline: each goal, then its children in `GoalCascade.ordered` order.

- **Indent follows tree depth, not level.** 16pt per depth, as D3 steps (depth 1 `pl-8`, then +16px per depth). Depth 0 is a root.
- **Narrow two-pane (pane content under 320pt):** 8pt per depth, capped at depth 3 (24pt). Deeper rows stay at 24pt; the level label carries the level.
- **No collapse.** D3, D11 and D12 draw no disclosure chevrons, so every row is always expanded. No chevron, and no expand/collapse VoiceOver action.
- **Level label on every row,** as D3 draws, not only where a level is skipped. Labels: `Life`, `Year`, `Quarter`, `Month`, `Week`, `Day`. A Day goal whose parent is also a Day goal reads `Day → Day` (D3). Style: `.caption.weight(.semibold)`, `ink.secondary`, `bg.secondary` fill, 4pt corners.
- **Row contents:** leading status circle (§4.4 list behaviour: tap marks `Done`; tap on `Done` or `Cancelled` returns `To Do`; touch and hold opens the four-status menu), level label, title, trailing rollup. Rows with active descendants show the percent and the 6pt rollup bar (§4.3). Rows without show the percent, or `Done` in `#15803D` when Done. A Cancelled title is struck through, `ink.tertiary`.
- **Narrow two-pane rows** follow §4.4 narrow goal rows: the title first at full row width; under it a meta row starting with the status circle, then the level label, then the rollup. If the meta row doesn't fit, the label wraps to its own line and the circle stays first.
- **Selected row** (two panes): `accent.tint` fill with a 4pt `accent.primary` leading bar, as D3.
- Tapping a row selects it: two panes show it in the inspector; one pane pushes the inspector (`‹ Goals`, §3.2).
- **VoiceOver:** `"<Title>, <Level> goal, status <Status>, <Percent>% complete, <Done> of <Active> active steps done"`; for `Day → Day`, `"<Title>, Day sub-goal of a Day goal, …"`. Depth is read as `"level <depth + 1>"`. Actions: `Mark To Do`, `Mark Doing`, `Mark Done`, `Mark Cancelled`. No domain in MVP1.

### 4.11.3 Trimmed inspector (detail)

Top to bottom:
1. **Ancestor strip** (§4.2), kept. Crumbs read `<Level>: <Title>`, joined by `›`. Hidden for a root goal.
2. **Parent-done banner** (§4.3) when it applies. It ships in PR 3.
3. **Title card:** title (`.title2.weight(.semibold)`); under it the level label and the period (`Life`, `2027`, `Q1 2027`, `Mar 2027`, `Week 51, 2026`, `Wed, Dec 30`); then the status control.
4. **Status: the §4.4 inspector 4-segment control** `To Do | Doing | Done | Cancelled`, not the circle. Selected segment `accent.primary` fill, white text. At accessibility sizes it becomes a vertical stacked picker (§5.1). VoiceOver: a picker; each segment `"Status, <Status>"` with the selected trait.
5. **Live recursive rollup** (§4.3), kept. Label `LIVE RECURSIVE ROLLUP`. Line: `<Done> of <Active> active steps done`, plus ` · <N> Cancelled excluded from denominator` when N > 0. A goal with no active descendants shows its own status instead.
6. **Child goals:** label `CHILD GOALS (<N>)`, direct children only, each with status circle, title and trailing rollup or status. Tapping a child selects it. The `Add child goal…` row (§4.11.4) sits under the list from PR 2.
7. **Delete**, at the bottom (§4.11.6), from PR 3.

`Edit` is a plain `accent.primary` text button, trailing in the inspector header (two panes) or the navigation bar (one pane), 44pt hit area. VoiceOver label `Edit`, hint `Edits the title, level, period and parent.`

Not shown in MVP1: domain pill, SMART Description, Motivation, Future Me, tags, linked tasks, Spread jump, the `…` button.

**Two panes with nothing selected:** the inspector shows `Select a goal` (`.headline`, `ink.secondary`, centred).

### 4.11.4 Add and edit

**Adding stays title-only (§4.1).** Return creates the goal at once, with no picker.
- **Quick-Add in the tree** makes a root goal. Level = the selected pill; when the pill is `All`, level `Day` (§4.11.5). Period = the current period of that level.
- **`Add child goal…` in the inspector** makes a child of the inspected goal. Placeholder `Add child goal…` (named difference: D3 reads "inherits Health & defaults", which is MVP2 content). Level = the next level below the parent; under a Day parent it is `Day` (Day→Day). Period = the period of that level that contains today when it lies inside the parent's period, otherwise the first period of that level inside the parent's period. A Day→Day child takes its parent's day.
- In two panes the new goal is selected in the inspector; in one pane it is selected in the tree and opens on tap.

**Editing** opens from `Edit`. It replaces the inspector content in the same pane (two panes) or pushes one screen from the inspector (one pane). No sheet, no stacked modal (§3.3). Header: leading `Cancel`, title `Edit Goal`, trailing `Save` (semibold). In narrow two-pane, `Cancel` and `Save` take their own row and `Edit Goal` sits on one line below (G2b). Fields, top to bottom (G1, G2b):

1. **TITLE**: text field.
2. **LEVEL**: six capsules `Life | Year | Quarter | Month | Week | Day`, wrapping as needed, each 44pt. Selected: `accent.primary` fill, white text. Unavailable: `bg.secondary` fill, `ink.tertiary` text, not tappable. Footnote under the row when any level is unavailable, for example `Its parent is a Year goal, so it must be Quarter or lower.` Under a Day parent: `Its parent is a Day goal, so it must be a Day goal.`
3. **PERIOD**:
   - Life: no control; the row reads `Life goals have no period.`
   - Year, Quarter, Month, Week: a stepper row, leading `chevron.left`, centred period, trailing `chevron.right`, with the date span as a footnote (`Jan 1 – Mar 31, 2027`). Labels: `2027`, `Q1 2027`, `Mar 2027`, `Week 51, 2026`. Weeks are ISO weeks.
   - Day: a native graphical date picker.
   - A Day goal whose parent is a Day goal on the same day shows its day as fixed text with `Same day as its parent.` It moves by re-dating the parent (Decisions 2026-12-29).
   - Stepper buttons stop at the parent's period bounds. VoiceOver: buttons `Previous <level>` / `Next <level>`; the value is a header.
4. **PARENT**: a grouped list. First row `None (top level)`. Then each valid parent as `<Level> · <Title>`, ordered by level, then `GoalCascade.ordered`. The current parent has a trailing `accent.primary` checkmark and `accent.tint` fill. Footnote: `Only goals above <Level> whose period contains <period> are listed.` When the level is Day: `Only goals whose period contains <day> are listed.` If there are none: `No goal can be its parent. It can stay at the top level.`

**Valid parents** (SAD §4 cascade invariants, `parentCandidates`):
- The parent's level is strictly above the goal's level. Skipped levels are fine: a Day goal may sit under a Quarter or Life goal.
- Day→Day: a Day goal may sit under a Day goal.
- Nothing but a Day goal may sit under a Day goal.
- The goal's period must lie inside the parent's period. A Day→Day child must share its parent's day, unless rollover already split them (ADR-13); that pair stays valid.
- Not the goal itself, not a descendant, not a Cancelled goal (the current parent stays listed).
- The deepest descendant may not end up deeper than depth 6 (max display depth 6).
- `None (top level)` is always allowed.

**Changing the level** keeps the goal's dates where it can: the new period is the one of the new level that contains the old period's start (or today when moving from Life), then clamped into the parent's period. If the new level would break a child (a child not below it, or a child's period outside it), `Save` is disabled and the footnote reads `Can't change to <Level>: <N> sub-goals wouldn't fit.` (`1 sub-goal wouldn't fit.`)

**Changing the parent** keeps the period if it fits; otherwise the period moves to the nearest period of the same level inside the new parent, and the footnote reads `Period moves to <period> to fit the new parent.`

**Re-dating a Day parent** moves its same-day sub-goals with it, Done and Cancelled included (Decisions 2026-12-29). Before `Save`, a footnote reads `<N> sub-goals on this day will move with it.` (`1 sub-goal on this day will move with it.`)

`Save` is disabled while the title is empty. `Cancel` discards the edits. VoiceOver labels: `Title`, `Level, <Level>` (unavailable levels add `, unavailable`), `Parent, <Level>, <Title>` or `Parent, none, top level`, `Cancel`, `Save`.

### 4.11.5 Default period for a new root goal

- Pill `All`: the new root is a **Day goal for today**. Today Quick-Add already makes Day goals for today, and a Day goal can be moved to any level or period in Edit.
- A level pill: that level, in the current period (this year, quarter, month, week, or today). `Life` has no period.

### 4.11.6 Empty tree and delete

**Empty tree** (no goals): in place of the tree card, centred, `No goals yet` (`.headline`, `ink.primary`) and `Add a goal above to start your tree.` (`.subheadline`, `ink.secondary`). Quick-Add and the pills stay. VoiceOver reads both lines as static text.

**Delete** sits at the bottom of the inspector, after the child goals, leading aligned, plain text in `semantic.destructive` `#BA1A1A`, 44pt tall, scrolling with the content (D3).
- With descendants: `Delete Subtree (<N> descendants)…`; `Delete Subtree (1 descendant)…`
- With none: `Delete Goal…`
- VoiceOver label `Delete subtree, <N> descendants` / `Delete goal`, hint `Asks for confirmation.`

**Confirmation** is a native destructive alert (§4.7):
- N > 1: `Delete "<Title>" and its <N> descendant goals? This removes them from this device and iCloud.`
- N = 1: `Delete "<Title>" and its 1 descendant goal? This removes them from this device and iCloud.`
- N = 0: `Delete "<Title>"? This removes it from this device and iCloud.`
- Buttons: `Delete Subtree` (destructive) when N > 0, `Delete` (destructive) when N = 0, and `Cancel`.

After deleting, two panes select the deleted goal's parent, or show `Select a goal` if it was a root; one pane returns to the tree.

### 4.11.7 Today rows

§4.4: a Today goal row opens that goal once the Goals tab and its detail view are built. So tapping a Today goal row opens it in the Goals inspector when PR 1 lands. It does not wait for MVP2.

### 4.11.8 Split across the 3 PRs

- **PR 1, tree/selection/detail:** §4.11.1, §4.11.2, §4.11.3 without `Edit`, `Add child goal…` and delete; empty tree; `Select a goal`; Today row tap opens the goal.
- **PR 2, add/edit:** Quick-Add root and child defaults, `Edit` and the G1/G2b picker.
- **PR 3, cascade delete and parent-done prompt:** delete button and alert, parent-done banner in the inspector and on Today.

---

## 5. Accessibility (WCAG 2.2 AA) & Delight Pass

### 5.1 Accessibility
- **Contrast:** All text tokens ≥ 4.5:1 (primary ink 16.2:1+, tertiary ink 5.3:1+, all 8 domain pills 4.9:1–6.7:1); all UI strokes, dots, and progress fills ≥ 3.0:1.
- **VoiceOver:**
  - Goal rows announce: `"<Title>, <Timeframe> goal, <Domain> domain, status <Status>, <Percent>% complete, <Done> of <Active> active steps done"` with custom accessibility actions (`Mark To Do`, `Mark Doing`, `Mark Done`, `Mark Cancelled`, `Inspect Goal`). On Today, `Inspect Goal` is not offered until the Goals tab build (§4.4).
  - Reminder rows on Today's Tasks follow §4.10.7.
  - Pinned Ancestor Cascade Strip uses `.accessibilityElement(children: .contain)` with `"Ancestor path"` label and individual tappable crumbs.
  - EventKit timeline blocks announce `"<Event Title>, <Start> to <End>, <Calendar Name>, read-only Apple Calendar event"`.
  - Rollover pill, once the review sheet is built: a button. N = 0 label `Rollover`, hint `Opens Rollover Review.` N = 1 label `Rollover (1)`, hint `1 unfinished goal rolled over. Opens Rollover Review.` N > 1 label `Rollover (N)`, hint `N unfinished goals rolled over. Opens Rollover Review.` Banner `Review` button: label `Review`, hint `Opens Rollover Review.`
- **Dynamic Type (200%):** At `.accessibility3` and above, rows with a domain pill beside the title wrap vertically (status is shown by the leading status circle) via `ViewThatFits` / `Layout`; inspector segmented controls switch to vertical stacked pickers so zero text truncates or overlaps at compact one-pane widths (`390pt` tested width). On Today, the header scrolls with the first pane's content at accessibility text sizes (§3.1).
- **Reduce Motion:** When `accessibilityReduceMotion` is enabled, fold/unfold transitions and progress bar updates use instant crossfade (`.animation(.none)` or subtle opacity) instead of spring slides.

### 5.2 Delight Pass
- **Tactile Paper Hinge:** Two-pane spreads use a warm linen gutter (`bg.secondary`, at least `24pt` per §3.1 — fixed `24pt` centre spine when flat; centred on Apple's division frame when partly folded) with a `1pt` centre crease (`border.hinge`) so the Duo feels like an opened fine-stationery planner rather than two cramped web columns.
- **Micro-Haptics:** Native `sensoryFeedback(.success)` on marking a goal `Done` or accepting `"All steps complete. Mark parent done?"`; subtle `.selection` haptic when switching statuses or tapping ancestor crumbs.
- **Non-Punitive Cancellation:** Marking a goal `Cancelled` smoothly animates the parent's recursive rollup bar upward (excluding the cancelled item from the denominator) with calm copy — reinforcing that pruning scope is healthy planning, not failure.

---

## Changelog

- **Rev 2.1 screens (2026-12-23):** Redrawn D1–D7 and added D8–D12 for SAD Rev 2.1: system tab placement (vertical side tabs on the Duo outer display and inner landscape; horizontal bottom tabs on inner portrait and other iPhones), all orientations, width-based posture, outer-display frames in Duo proportions instead of 390×844, partly folded vertical and horizontal folds, and large-iPhone landscape. v2.0 screen IDs listed as retired in §1.
- **Rev 2.1 screens, review fixes (2026-12-23):** D12 tab icons changed to the shared set; D11 horizontal gutter with `24pt` minimum height, centred on the division frame from Apple's API; D6 sans-serif fallback restored and domain chips laid out two per row; D8 right-pane titles wrap to two lines with chips on their own row and the quick-add placeholder shown in full; side tab icons aligned across screens (D3, D5, D6 with D1; D4 with D2). Screen IDs updated for D3, D4, D5, D6, D8, D11 and D12. §1 retired note and §3.3 vertical-bar notes reworded.
- **Pane-width rules (2026-12-23):** SAD Rev 2.1 §3 pane-width and gutter rules settled in §3.1 (flat 50/50 across shell content width, partly folded vertical/horizontal division frames, shell-local geometry).
- **Rev 2.2 (2026-12-23):** Today rulings for slice #4. Today header keeps only the glyph, "Today", the date and the `Rollover` pill (glyph, title and date in the left pane; pill at the right pane's trailing edge); `Day` menu, search and `…` removed from D1, D2, D8, D9 and D10. Title 34pt in two panes, 28pt in one pane. Canvas `#F7F5F0`; gutter `24pt`; outer margins `24pt` two panes, `20pt` one pane; new `16pt` gap between pane content and gutter. Vertical gutter runs from the header's bottom edge to the bottom of the display, behind a bottom tab bar. Fold crease stated as `1pt` (§2.1, §3.1, §5.2). Rows use the leading status circle only, with tap and touch-and-hold behaviour defined. Calendar blocks use the calendar's own colour, 12% fill, no domain label; all-day row and timeline range rules added. `Rollover` pill always shown, amber when goals rolled over; banner two-pane only, hidden at zero. Next-event strip and one-pane switcher behaviour defined. Light mode only for v2.0. Stitch: D1, D2, D8, D9, D10 and D11 updated in place; D13 (Today, partly folded horizontal fold) added. Contact sheet updated with D13.
- **Rev 2.2, Today and rollover product defaults (2026-12-23):** Source: Jared's product defaults of 2026-12-23 (Decisions page, "2026-12-23: Today screen and rollover behavior"), plus design rulings for the interim Today look and D7. Quick-Add on Today creates only a Day goal, placeholder "Add today's goal…"; "Add today's goal or task…" returns with the Tasks tab build. Tasks on Today are read-only until the Tasks tab build (no circle or capsule, status as plain footnote text, `View only` header label, static VoiceOver text). Goal rows on Today do nothing when tapped and offer no `Inspect Goal` until the Goals tab build; the status circle keeps its behaviour. The parent-done prompt arrives with the Goals tab build, including on Today. D7 behaviour defined: list, held choices, top `Done` = `Apply`, top `Cancel` discards, `Keep All Today`, `Tomorrow`, every goal starts on `Keep Today`, third choice `Cancel Goal`, manual check, empty state, and N as the list count. Stitch: D1, D2, D8, D9, D10 and D13 updated in place (placeholder, read-only task rows, `Rollover (3)`); D7 updated in place (`Cancel Goal`). Contact sheet updated with D7 and D13.
- **Rev 2.2, correction pass (2026-12-23):** Crease wording replaced verbatim in §2.1, §3.1 and §5.2. Today frames: banner copy "3 unfinished goals rolled over", no truncation; right-pane cards and the `Rollover` pill share the right edge, `24pt` from the side tab bar (D1, D10 `pr-1` removed); current-time line drawn behind opaque event blocks; `EventKit` chip and calendar footer removed; `Done` titles no longer struck through (D2, D9 goals, Today task rows); Cancelled goal rows lose reduced opacity and use `#6B655F` struck-through text; goal and task lists in one grouped card per section with `#E6E1D8` dividers; D2/D9 quick-add uses the filled `Add` button; 1:00 PM label added; D13 uses D8's font stack and tab bar; quick-add scripts add a goal row. Colour only: D3, D4, D5, D6, D7, D11 and D12 canvas `#F7F5F0`; D3, D5, D6 and D12 gutters `#EFECE5` with a `1pt` `#DDD7CC` crease and edge hairlines removed (D4 and D7 draw no filled gutter; D11 already done); D3 and D5 Done rows lose the title strikethrough. D7 sub-goals (source: Jared's "Follow-up on Rollover Review", 2026-12-23, plus design rulings): swipe-to-close equals `Cancel`, following rules, `Cancel Goal` not spreading, sub-goal placement and caption, single selected style, VoiceOver announcements; D7 sample redrawn with a sub-goal. Doc also states grouped lists, banner copy, the `Add` button, now-line behind blocks, equal hour heights, and midnight clipping.
- **Rev 2.2, Today header spacing (2026-12-23):** Today header rules added in §3.1, matching duo-planner PR #21: `12pt` between the glyph and the text; `12pt` above and below the header row; the glyph centred vertically on the title and date together; the title and date stacked with no extra gap, the date in `.subheadline`, `ink.secondary`; pane content and the vertical gutter both start at the header's bottom edge with no extra gap. Doc only; no frames redrawn. Where the Today frames differ (glyph-to-text gap, space above and below the header row on D8 and D13, date size and D2/D9 date colour, `4pt` gap above pane content and above the D1/D10 gutter), the doc values win.
- **Rev 2.2, Today header at accessibility text sizes (2026-12-23):** Added in §3.1: at accessibility text sizes the Today header scrolls with the first pane's content in every Today layout instead of staying fixed, with the gutter, `Rollover` pill, switcher and opening position defined for that case. Raised by the duo-planner PR #21 code review for the horizontal fold. Doc only; no frames redrawn.
- **Rev 2.2, calendar access and pending items (2026-12-23):** §4.5 now separates never asked, denied or write-only, restricted, and full access with no events, with copy for each; §3.2 matches. Two items marked Pending Bill: the automatic calendar prompt on first open (§4.5), and whether a sub-goal may be on a different day from its parent (§4.6), with the review sheet's choices not to be built until he answers. Doc only; no frames redrawn.
- **Rev 2.2, wording fixes from the duo-planner PR #23 review (2026-12-23):** Status line dates and sources Rev 2.2 separately (header); this document wins only where it names a difference from a frame (§1, §3.1); Schedule opens at the top in one pane at accessibility text sizes (§3.1, §4.5); the next-event strip needs full calendar access (§3.2); pill and banner depend on N (§3.1, §4.6); `Mark To Do` and the calendar name added to VoiceOver (§5.1). Doc only; no frames redrawn.
- **Rev 2.3 (2026-12-23):** Follow-ups from the duo-planner PR #23 review. §4.6: interim, information-only pill and banner until the review sheet is built, and what they open afterwards. §4.5: the calendar opens at the top at every text size when now is outside the displayed range. Doc only; no frames redrawn.
- **Narrow-pane two-pane (2026-12-29):** Mugatu locked the under-320pt pane rules in §3.1. Slice A of issue #38 builds header, gutter, insets, Rollover entry, banner wrap, and Quick-Add. Goal rows and calendar blocks follow in slice B.
- **Reminders on Today's Tasks (2026-12-30):** Landed Mugatu's §4.10 draft. Today's Tasks reads chosen Apple Reminders lists, with overdue and due-today groups, two-way check-off, and the Reminder Lists sheet. §4.4 interim read-only task rows are superseded for MVP1. Stitch: R1e–R15 added to §1.
- **Rev 2.4 (2026-12-29):** D7 Rollover Review lock for Today Build 6a. §4.6 Pending Bill gate retired: Bill locked 2026-12-27, "Yes, a goal and its sub-goal can be on different days after a rollover review and stay linked." (SAD Rev 2.2 §4, ADR-13). Header status and Source Docs now name SAD Rev 2.2 (Dinesh FYI 28-01). Locked sheet chrome: title `Rollover Review`, toolbar `Cancel` and `Done`, `Keep All Today`, summary labels and count copy, cancelled rollup note, `Apply Rollover Decisions (N)`, margins, empty state. One-pane layout (D14) and horizontal-fold layout (D15) are one scrolling column; side-by-side stays two columns (D7). Banner button copy `Review` and its style. Quiet pill VoiceOver when N is 0. Stitch: added D14 `107e595002bb4cbc87b28793e08273bb` and D15 `7c42e6b0d68d4e419253942afee7316f`. D7 not redrawn; named difference: D7 draws `Done` as a filled button, build a native toolbar text button. D15 differences named in §4.6. Contact sheet updated.
- **Rev 2.5 (2026-12-30):** §4.11 Goals tab (MVP1) — Mugatu ruling.
