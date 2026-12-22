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

## Persistence

- SwiftData + CloudKit private DB.
- CloudKit-safe schema: no `@Attribute(.unique)`; stored fields optional or defaulted; relationships optional with explicit inverses.
- Versioned schemas from V1. Never edit a released schema in place.
