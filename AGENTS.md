# duo-planner agent rules

Native iOS planner. Swift / SwiftUI. iOS 18.0+. Isolated repo.

## Caps

- Hand-written production code churn (additions + deletions) per PR: planning target ~300, hard cap 380.
- Excluded from the cap: tests, docs/config, generated Xcode project files (`project.pbxproj`, schemes, asset catalogs, entitlements).

## Core purity

- `Packages/DuoPlannerCore` is pure Swift. Allowed imports: `Foundation`, `Observation`.
- Forbidden in core: `SwiftUI`, `SwiftData`, `CloudKit`, `UIKit`, `EventKit`.
- The app depends on core. Core never depends on the app or any Apple-only framework.

## Dependencies

- Zero third-party packages without Bill's OK.
- Apple built-ins only.

## Git / CI

- No direct push to `main`. Open a PR.
- Run `make ci` before every push. Paste the exact output in the PR body or a PR comment.
- One slice per PR.
- MacBook app-macos merge gate: `scripts/macbook-gate.sh <commit-sha>`. See `scripts/README-macbook-gate.md`.

## Persistence

- SwiftData + CloudKit private DB.
- CloudKit-safe schema: no `@Attribute(.unique)`; stored fields optional or defaulted; relationships optional with explicit inverses.
- Versioned schemas from V1. Never edit a released schema in place.

## v2.0 Architecture & Visual Lock

Authoritative references for v2.0 implementation:

- [SAD Rev 2.2](https://app.notion.com/p/43ec4bcef238818caa3dd4c1d0db5f85) (locked system design)
- [PRD v2.0](https://app.notion.com/p/43ec4bcef23881c9897be27af4bd6dd8) (locked product requirements)
- Visual lock: [`docs/ux/duo-planner-v2.md`](docs/ux/duo-planner-v2.md) — Stitch Project ID `595991512701489180`, screens **D1–D13**

**Shell & layout**

- Native 4-tab `TabView` (`Today`, `Goals`, `Tasks`, `Vision`) with system placement: side tabs on the iPhone Duo's outer display and inner landscape, bottom tabs in inner portrait and on other iPhones. Never pin or override the placement.
- Two panes at regular horizontal size class, one at compact, in all iPhone orientations, with no aspect-ratio or orientation rule. When flat, **50/50** of the shell's content width with a **24pt** gutter. When partly folded, the gutter follows Apple's division frame (**24pt** minimum) and panes may be unequal; a horizontal fold stacks the panes. No stacked modals (inline inspectors / single-depth `NavigationStack` push only; D7 rollover sheet and cascade-delete `confirmationDialog` are the exceptions).

**Schema & migration**

- `DuoPlannerSchemaV2` (version **2.0.0**): lightweight V1 → V2 migration — `GoalRecord`, `TaskRecord` (nullable `goalID`), append-only `ReflectionRecord`, Vision records.
- Never edit `DuoPlannerSchemaV1` in place.

**Domain & goal rules**

- `GoalStatus`: **To Do**, **Doing**, **Done**, **Cancelled** — **Cancelled** excluded from progress rollup numerator and denominator.
- Eight fixed root-locked `LifeDomain` values (inherited down the tree).
- **Day → Day** same-period sub-goals allowed.
- Subtree cascade delete unlinks affected tasks to **standalone** (`goalID = nil`).

**Build workflow**

- Open a **plan-only draft PR** before every build PR: list files to touch, approach, and planned hand-written production-code churn (additions + deletions).
