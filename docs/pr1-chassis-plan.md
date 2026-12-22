# PR #1 Chassis — plan (build run follows)

Plan-only. No production code in this PR. Locked to SAD Rev 1.0 §§2–4, §6, §9.

Repo today: `main` holds `README.md` only. Chassis lands on `feat/pr1-chassis`.

## Scope

Establish the repo chassis:

1. Rules + CI (`AGENTS.md`, `.cursor/rules/`, `Makefile`, GitHub Actions).
2. Pure-Swift `Packages/DuoPlannerCore` (Foundation + Observation only).
3. iOS 18.0+ `Apps/DuoPlannerApp` empty shell with CloudKit-safe SwiftData V1 schema.

Out of scope (later PRs): cascade validation, progress roll-up, spread projection, `SwiftDataGoalRepository`, `EventKitCalendarProvider`, `DisplayPosture`, spread views, router navigation methods beyond initial state.

## Files to create / touch

### Create

| Path | Kind |
| --- | --- |
| `AGENTS.md` | docs/config |
| `.cursor/rules/duo-planner.mdc` | docs/config |
| `Makefile` | docs/config |
| `.github/workflows/ci.yml` | docs/config |
| `.gitignore` | docs/config |
| `Packages/DuoPlannerCore/Package.swift` | docs/config |
| `Packages/DuoPlannerCore/Sources/DuoPlannerCore/TimeframeLevel.swift` | production |
| `Packages/DuoPlannerCore/Sources/DuoPlannerCore/PeriodKey.swift` | production |
| `Packages/DuoPlannerCore/Sources/DuoPlannerCore/Goal.swift` | production |
| `Packages/DuoPlannerCore/Sources/DuoPlannerCore/PlannerRouter.swift` | production |
| `Packages/DuoPlannerCore/Sources/DuoPlannerCore/GoalRepository.swift` | production |
| `Packages/DuoPlannerCore/Sources/DuoPlannerCore/CalendarEventProviding.swift` | production |
| `Packages/DuoPlannerCore/Tests/DuoPlannerCoreTests/TimeframeLevelTests.swift` | tests |
| `Packages/DuoPlannerCore/Tests/DuoPlannerCoreTests/PeriodKeyTests.swift` | tests |
| `Packages/DuoPlannerCore/Tests/DuoPlannerCoreTests/GoalTests.swift` | tests |
| `Packages/DuoPlannerCore/Tests/DuoPlannerCoreTests/PlannerRouterTests.swift` | tests |
| `Apps/DuoPlannerApp/DuoPlannerApp.xcodeproj/project.pbxproj` | docs/config |
| `Apps/DuoPlannerApp/DuoPlannerApp.xcodeproj/xcshareddata/xcschemes/DuoPlannerApp.xcscheme` | docs/config |
| `Apps/DuoPlannerApp/DuoPlannerApp/DuoPlannerApp.swift` | production |
| `Apps/DuoPlannerApp/DuoPlannerApp/RootShellView.swift` | production |
| `Apps/DuoPlannerApp/DuoPlannerApp/Persistence/GoalRecord.swift` | production |
| `Apps/DuoPlannerApp/DuoPlannerApp/Persistence/DuoPlannerSchemaV1.swift` | production |
| `Apps/DuoPlannerApp/DuoPlannerApp/DuoPlannerApp.entitlements` | docs/config |
| `Apps/DuoPlannerApp/DuoPlannerApp/Assets.xcassets/Contents.json` | docs/config |
| `Apps/DuoPlannerApp/DuoPlannerApp/Assets.xcassets/AppIcon.appiconset/Contents.json` | docs/config |
| `Apps/DuoPlannerApp/DuoPlannerApp/Assets.xcassets/AccentColor.colorset/Contents.json` | docs/config |
| `Apps/DuoPlannerApp/DuoPlannerAppTests/SchemaSmokeTests.swift` | tests |

### Touch

| Path | Change |
| --- | --- |
| `README.md` | One-screen pointer: modules, `make ci`, iOS 18.0+, zero third-party packages |

`Info.plist` is generated (`GENERATE_INFOPLIST_FILE = YES`). Calendar usage string waits for PR #4.

## Architecture approach

### App target for `xcodebuild` on `macos-latest`, zero third-party packages

Hand-committed Xcode project. XcodeGen / Tuist are third-party and stay out.

- `Apps/DuoPlannerApp/DuoPlannerApp.xcodeproj` with shared scheme `DuoPlannerApp`.
- App target: iOS 18.0, SwiftUI lifecycle, local Swift package reference `XCLocalSwiftPackageReference` → `../../Packages/DuoPlannerCore`, product `DuoPlannerCore`.
- Unit-test target `DuoPlannerAppTests` hosts on the app; smoke-opens an in-memory `ModelContainer` with `DuoPlannerSchemaV1`.
- Simulator CI: `CODE_SIGNING_ALLOWED=NO`. Entitlements file lists the app’s iCloud container only; unsigned simulator builds still compile.
- `macos-latest` job:
  1. `make ci` (core tests + import grep; Xcode’s Swift runs this).
  2. Resolve an available iPhone Simulator via `xcodebuild -showdestinations`.
  3. `xcodebuild -project Apps/DuoPlannerApp/DuoPlannerApp.xcodeproj -scheme DuoPlannerApp -destination '<resolved>' -sdk iphonesimulator CODE_SIGNING_ALLOWED=NO build test`

`ubuntu-latest` job: install a pinned Swift 6.1.x toolchain (`swift-actions/setup-swift`), then `make ci`.

`make ci`:

```text
swift test --package-path Packages/DuoPlannerCore
# fail if any Packages/DuoPlannerCore source imports
# SwiftUI | SwiftData | CloudKit | UIKit | EventKit
```

SAD §2: both jobs call `make ci`. macOS then runs `xcodebuild`.

### `PlannerRouter` + `@Observable` on Linux and iOS 18

SAD §3 locks a single `@Observable` `PlannerRouter` in `DuoPlannerCore`, owned at the root scene above the layout shell.

`Observation` is a Swift toolchain library, not an Apple-only framework. It is absent from the forbidden-import grep. Core may `import Observation`. Core still must not import SwiftUI / SwiftData / CloudKit / UIKit / EventKit.

Linux (`ubuntu-latest`, `swift test`):

- Pin Swift **6.1.x**. `@Observable` compiles on the open-source Linux toolchain at 6.1. Swift 6.2.3 had a Linux `@Observable` macro regression (`shouldNotifyObservers` / mangled unique names). Do not float to latest 6.2.x on Ubuntu until a 6.1 pin is proven green; bump only after `swift test` passes.
- Tests construct `PlannerRouter()` and assert stored state. No SwiftUI host required.
- Types: `final class PlannerRouter` marked `@Observable`. Nested enums (`WorkspaceMode`, `PlannerDestination`) stay Foundation-only.

iOS 18.0+ SwiftUI:

- Root scene: `@State private var router = PlannerRouter()`.
- Pass `router` into the shell; child views read properties directly. `@Bindable` only where a view writes.
- No `ObservableObject` / `@Published` / Combine. iOS 18 Observation tracking binds `@Observable` classes from any module.

Fallback, only if the pinned Linux toolchain still fails `@Observable`: keep `PlannerRouter` as a `final class` with the same stored properties and no Apple imports, and wrap observation in the app. Prefer the locked SAD shape (`@Observable` in core) first.

PR #1 router surface (initial state only; navigation methods are PR #3):

- `activeSpread: PeriodKey` default `PeriodKey.life`
- `mode: WorkspaceMode` default `.spread`
- `selectedGoalID: UUID?` default `nil`
- `navStack: [PlannerDestination]` default `[]`
- `activeEditorID: UUID?` default `nil`
- `scrollAnchors: [String: String]` default `[:]` (period raw value → anchor id)

### Core models (PR #1)

- `TimeframeLevel`: `life, year, quarter, month, week, day` with `Comparable` in that order.
- `PeriodKey`: value type pinned to a level. Canonical raw strings: `life`, `2026`, `2026-Q2`, `2026-04`, `2026-W14`, `2026-04-03`. Parse + reject mismatch with level. (`life` is required by this chassis brief; SAD §4 examples start at year.)
- `Goal`: `id`, `title`, `level`, `periodKey`, `parentID`, `status`, `sortOrder`, `updatedAt`. `GoalStatus`: `active`, `completed`, `archived`.
- `GoalRepository`: load by `periodKey`, load goal / descendants / ancestors, save, delete. Protocol only; SwiftData adapter is PR #2. In-memory fake can wait unless a chassis test needs it.
- `CalendarEventProvider` + `CalendarEventItem` + `CalendarAuthStatus` (`notDetermined`, `authorized`, `denied`, `restricted`, `writeOnly`) + `StubCalendarEventProvider`. EventKit adapter is PR #4.

### Persistence (app)

`DuoPlannerSchemaV1: VersionedSchema` lists `GoalRecord.self`. `DuoPlannerMigrationPlan: SchemaMigrationPlan` with `schemas: [DuoPlannerSchemaV1.self]`, `stages: []`.

`GoalRecord` CloudKit rules from PR #1:

- No `@Attribute(.unique)`.
- Stored fields defaulted: `id = UUID()`, `title = ""`, `levelRaw = "life"`, `periodKey = "life"`, `statusRaw = "active"`, `sortOrder = 0`, `updatedAt = Date()`.
- `parent: GoalRecord?`
- `@Relationship(deleteRule: .nullify, inverse: \GoalRecord.children) var children: [GoalRecord]? = []`

`DuoPlannerApp` builds `ModelContainer(for: Schema(versionedSchema: DuoPlannerSchemaV1.self), migrationPlan: DuoPlannerMigrationPlan.self, configurations: …)` and injects it with `.modelContainer`. CloudKit private DB uses SwiftData’s default CloudKit integration once entitlements are present; schema stays CloudKit-legal even if a given simulator run is local-only.

Root shell: empty `RootShellView` reading the router. No `DisplayPosture` yet (PR #3).

### Rules files

`AGENTS.md` + `.cursor/rules/duo-planner.mdc`:

- 380-line hand-written production churn cap (additions + deletions); planning target ~300; tests and docs/config excluded.
- `make ci` before every push; paste output in the PR.
- `DuoPlannerCore` stays pure Swift; forbidden Apple imports listed above.
- Zero third-party packages without Bill’s OK.
- No direct push to `main`.

## Line-count estimate

Hand-written **production** Swift = additions + deletions. Tests and docs/config excluded from the cap.

| File | Production | Tests | Docs/config |
| --- | ---: | ---: | ---: |
| `TimeframeLevel.swift` | 16 |  |  |
| `PeriodKey.swift` | 48 |  |  |
| `Goal.swift` | 24 |  |  |
| `PlannerRouter.swift` | 40 |  |  |
| `GoalRepository.swift` | 14 |  |  |
| `CalendarEventProviding.swift` | 38 |  |  |
| `GoalRecord.swift` | 28 |  |  |
| `DuoPlannerSchemaV1.swift` | 18 |  |  |
| `DuoPlannerApp.swift` | 24 |  |  |
| `RootShellView.swift` | 12 |  |  |
| Core tests (4 files) |  | 140 |  |
| `SchemaSmokeTests.swift` |  | 25 |  |
| `AGENTS.md` |  |  | 45 |
| `.cursor/rules/duo-planner.mdc` |  |  | 25 |
| `Makefile` |  |  | 28 |
| `.github/workflows/ci.yml` |  |  | 55 |
| `.gitignore` |  |  | 20 |
| `Package.swift` |  |  | 22 |
| `project.pbxproj` + scheme |  |  | generated |
| entitlements + asset catalogs |  |  | generated |
| `README.md` |  |  | 20 |
| **Totals** | **262** | **165** | **~215 + generated** |

Production total **262**. SAD chassis band is ~190–240; this estimate sits under the **≤300** planning target and the **380** hard cap. If `PeriodKey` parsing grows, cut router helpers first; do not drop CloudKit defaults or the Observation import.

## Confirmations

- Zero third-party packages. Apple SDKs + Swift toolchain only. No XcodeGen, no SPM externals.
- Zero Apple-only imports in `Packages/DuoPlannerCore`. Allowed: `Foundation`, `Observation`. CI grep fails on SwiftUI, SwiftData, CloudKit, UIKit, EventKit.
- CloudKit-safe SwiftData V1: no unique attributes; stored fields defaulted; optional parent/children with explicit inverse; `VersionedSchema` + empty `SchemaMigrationPlan` from PR #1.
- Plan-only PR contains this doc only. Build run writes the chassis.

## Build-run order

1. Rules, Makefile, gitignore, workflow.
2. `DuoPlannerCore` package + tests; `make ci` on Linux.
3. Hand-written Xcode project + schema + empty shell.
4. `make ci` output pasted into the build PR.
