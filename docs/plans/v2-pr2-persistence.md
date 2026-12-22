# Plan: v2 PR #2 — Persistence, Cascade, Rollover & V1→V2 Migration

**Status:** plan-only. No production or test code in this PR.  
**Base:** `main` @ `15b268ac` (v2 PR #1a + #1b merged).  
**Branch:** `feat/v2-pr2-persistence`.

SAD Rev 2.0 estimated this slice at ~260–320 production lines. After reading the live files, the honest full-slice estimate is **~400–430** additions + deletions. That exceeds the 360–380 review band and the **380 hard cap**. Build should split.

## Recommendation: split before any build

| Slice | Scope | Est. production churn |
| --- | --- | ---: |
| **v2 PR #2a** | Live V2 `ModelContainer` + `DuoPlannerMigrationPlan`; upgrade `SwiftDataGoalRepository` to SchemaV2; `SwiftDataRolloverStore`; core `RolloverService`; on-disk V1→V2 SQLite round-trip; Goal + rollover tests | **~210** (range 190–240) |
| **v2 PR #2b** | `SwiftDataTaskRepository`, `SwiftDataReflectionRepository`, `SwiftDataVisionRepository`; matching app tests; remaining Linux fakes | **~205** (range 185–230) |
| Full slice in one PR | Everything in the original #2 scope | **~415** (range 400–430) — **over cap** |

Do not start #2b until #2a is merged. #2b does not need another schema change.

`DuoPlannerSchemaV1` and top-level v1 `GoalRecord.swift` stay byte-identical (ADR-10). Nested `DuoPlannerSchemaV2.GoalRecord` is the live model after the container switch.

---

## What already exists on `main`

- Core protocols: `GoalRepository` (incl. default `goals(matching:)` and default `deleteSubtree` that deletes one-by-one and **does not unlink tasks**), `TaskRepository`, `ReflectionRepository`, `VisionRepository`, `RolloverStore`, `RolloverService`.
- `RolloverPlanner` is implemented and Linux-tested. **`RolloverService` has a protocol only — no concrete type.**
- `GoalStatus.init?(rawValue:)` already maps `active→toDo`, `completed→done`, `archived→cancelled`. There is **no** `GoalStatus(legacyOrV2RawValue:)`. Repositories should call `GoalStatus(rawValue:)`.
- `DuoPlannerSchemaV2` + lightweight `DuoPlannerMigrationPlan` landed in PR #1b. Live app and v1 tests still open `DuoPlannerSchemaV1` **without** the migration plan (SwiftData throws if the container schema is not the plan’s latest version).
- `SwiftDataGoalRepository` still maps V1 `GoalRecord` and drops every v2 field.
- In-memory `MemoryGoalRepository` fakes live only as private test actors. No Task / Reflection / Vision / Rollover fakes.

---

## v2 PR #2a — files

### Production Swift (counts toward cap)

| Action | Path | Est. add+del |
| --- | --- | ---: |
| Modify | `Apps/DuoPlannerApp/DuoPlannerApp/DuoPlannerApp.swift` | 8 |
| Modify | `Apps/DuoPlannerApp/DuoPlannerApp/Persistence/SwiftDataGoalRepository.swift` | 95 |
| Add | `Apps/DuoPlannerApp/DuoPlannerApp/Persistence/SwiftDataRolloverStore.swift` | 48 |
| Add | `Packages/DuoPlannerCore/Sources/DuoPlannerCore/RolloverService.swift` | 42 |
| Modify (optional, recommended) | `Packages/DuoPlannerCore/Sources/DuoPlannerCore/RolloverPlanner.swift` | 18 |
| **#2a production total** | | **~211** |

Keep `SwiftDataGoalRepository` churn down with `private typealias GoalRecord = DuoPlannerSchemaV2.GoalRecord` so the existing fetch/save skeleton stays. A full rewrite of the 114-line file would roughly double that file’s churn.

### Tests (excluded from cap)

| Action | Path |
| --- | --- |
| Modify | `Apps/DuoPlannerApp/DuoPlannerAppTests/SchemaSmokeTests.swift` — open V2 + migration plan; stop inserting top-level V1 `GoalRecord` into the live schema |
| Modify | `Apps/DuoPlannerApp/DuoPlannerAppTests/GoalRepositoryTests.swift` — V2 container + migration plan; v2 field round-trip; `deleteSubtree` unlinks tasks |
| Modify | `Apps/DuoPlannerApp/DuoPlannerAppTests/DayWeekSpreadTests.swift` — `makeRepository()` opens V2 + plan |
| Modify | `Apps/DuoPlannerApp/DuoPlannerAppTests/HigherLevelSpreadTests.swift` — same |
| Keep | `Apps/DuoPlannerApp/DuoPlannerAppTests/SchemaV2SmokeTests.swift` — already on V2 + plan |
| Add | `Apps/DuoPlannerApp/DuoPlannerAppTests/SchemaV1toV2MigrationTests.swift` — real on-disk SQLite round-trip |
| Add | `Apps/DuoPlannerApp/DuoPlannerAppTests/RolloverStoreTests.swift` — idempotent Day rollover |
| Add | `Packages/DuoPlannerCore/Tests/DuoPlannerCoreTests/RolloverServiceTests.swift` — Linux fake store + service |

### Generated / docs (excluded)

- `Apps/DuoPlannerApp/DuoPlannerApp.xcodeproj/project.pbxproj` — register new app + test Swift files.

### Untouched in #2a

`Persistence/DuoPlannerSchemaV1.swift`, `Persistence/GoalRecord.swift`, `Persistence/DuoPlannerSchemaV2.swift` (unless a migration test proves a field-name bug), views, `RootShellView` (still constructs `SwiftDataGoalRepository(context:)`), Task/Reflection/Vision adapters.

---

## v2 PR #2a — approach

1. **Live container.** `DuoPlannerApp` opens `Schema(versionedSchema: DuoPlannerSchemaV2.self)` with `migrationPlan: DuoPlannerMigrationPlan.self`. Keep the current non-CloudKit `ModelContainer` initializer; CloudKit wiring is out of this slice.
2. **Goal adapter.** Map every v2 field (`goalDescription` ↔ `descriptionText` in the brief; stored name is `goalDescription`). Read status with `GoalStatus(rawValue:)` so leftover `active` / `completed` / `archived` still load. Write 4-state raw values on save. Keep `GoalCascade.validate` on save, including re-validating children after a parent edit. Root-lock domain: persist `domainRaw` only when `parentID == nil`; descendants store `nil`.
3. **`deleteSubtree`.** Override the protocol default. Compute `GoalCascade.subtree`, set `task.goal = nil` for every `TaskRecord` linked into that set, delete descendants then root, **one** `context.save()`. Tasks remain as standalone rows.
4. **Rollover.** `SwiftDataRolloverStore.rolloverCandidates` loads goals and returns `RolloverPlanner.candidates`. `applyPeriodMoves` writes the given goals and saves once. Add `DefaultRolloverService` in core over `RolloverPlanner` + `RolloverStore`: `runRollover` plans then applies; second run is a no-op. `apply(_:to:today:)` loads the goal, runs `RolloverPlanner.apply`, persists via `applyPeriodMoves`.
5. **Day→Day rollover (flag).** `RolloverPlanner.moved` rewrites one Day goal. A Done/Cancelled Day child is not a candidate, so moving the parent to today would leave the child on yesterday and break ADR-06 (`periodKey` must match). Recommended #2a core fix: when a Day goal moves, also move Day descendants that still share the old `periodKey`, preserving `rolledOverFromPeriodKey` if already set. Cover with a Linux test. If this is deferred, document it as a known hole.
6. **Migration test.** Temp directory SQLite URL. Open V1-only container (no plan). Insert V1 `GoalRecord`s with `statusRaw` `active` / `completed` / `archived` and a parent/child pair. Drop the container. Reopen the **same file URL** with SchemaV2 + `DuoPlannerMigrationPlan`. Assert ids/titles/periodKeys/parent links survive, statuses map to v2, and new fields are `nil` / `[]`. Also assert a post-migration repository save rewrites `statusRaw` to `toDo` / `done` / `cancelled`.

---

## v2 PR #2b — files

### Production Swift

| Action | Path | Est. add+del |
| --- | --- | ---: |
| Add | `Apps/DuoPlannerApp/DuoPlannerApp/Persistence/SwiftDataTaskRepository.swift` | 95 |
| Add | `Apps/DuoPlannerApp/DuoPlannerApp/Persistence/SwiftDataReflectionRepository.swift` | 52 |
| Add | `Apps/DuoPlannerApp/DuoPlannerApp/Persistence/SwiftDataVisionRepository.swift` | 58 |
| **#2b production total** | | **~205** |

### Tests (excluded)

| Action | Path |
| --- | --- |
| Add | `Apps/DuoPlannerApp/DuoPlannerAppTests/TaskRepositoryTests.swift` |
| Add | `Apps/DuoPlannerApp/DuoPlannerAppTests/ReflectionRepositoryTests.swift` |
| Add | `Apps/DuoPlannerApp/DuoPlannerAppTests/VisionRepositoryTests.swift` |
| Add | `Packages/DuoPlannerCore/Tests/DuoPlannerCoreTests/RepositoryFakeTests.swift` — `MemoryTaskRepository`, `MemoryReflectionRepository`, `MemoryVisionRepository` |

### Generated

- `project.pbxproj` — register the three adapters and three test files.

### #2b approach

- **Tasks.** Filters: `all`; `today` = `dueDate` on that local day **or** linked Day goal with `periodKey == today` (nil `today` → `[]`); `standalone` = `goal == nil`; `goalLinked` = `goal != nil`; `doing` / `done` by status. `link(taskID:to:)` sets or clears `TaskRecord.goal`. Sort by `sortOrder`, then title, then id.
- **Reflections.** `append` inserts only. List newest `createdAt` first. Optional `level` and `periodKey` filters. No update/delete API.
- **Vision.** `entry(for:)` returns the row for that `kindRaw` or `nil`. `save` fetch-or-creates by `kindRaw` (no unique constraint). If duplicates exist, keep the newest `updatedAt` and update that row.

SAD §6 also asks for in-memory fakes of every new protocol. Put those fakes in **core tests**, not `Sources/`, so they stay out of the production cap. `MemoryGoalRepository` already exists in test files; #2a adds `MemoryRolloverStore`.

---

## If the full slice were forced into one PR

Production files would be the union of #2a and #2b (~415). That fails the 380 cap. Do not raise the cap.

---

## Acceptance checks

### #2a

- App launches on SchemaV2; V1 stores open through the lightweight stage.
- `git diff main -- Apps/DuoPlannerApp/DuoPlannerApp/Persistence/DuoPlannerSchemaV1.swift Apps/DuoPlannerApp/DuoPlannerApp/Persistence/GoalRecord.swift` is empty.
- On-disk V1→V2 test passes for the three legacy statuses, parent/child links, and defaulted v2 fields.
- Goal CRUD still passes; v2 fields round-trip; save writes `toDo`/`doing`/`done`/`cancelled`.
- `deleteSubtree` removes exactly the core subtree and leaves previously linked tasks with `goalID == nil`.
- Invalid cascade still rejected on save.
- Day rollover moves unfinished past Day goals once; second run changes nothing; `rolledOverFromPeriodKey` is set only when empty; Done/Cancelled/non-Day goals stay put.
- `make ci` passes. macOS `xcodebuild build test` passes on GitHub Actions.
- Production churn ≤ 380, target ~210 for #2a.

### #2b

- All six task filters, save, delete, link, unlink.
- Reflection append-only newest-first listing, including level + periodKey filter.
- Vision fetch-or-create: first save inserts, second save updates the same `kind`, other kinds untouched.
- `make ci` + macOS app tests. Production churn ≤ 380, target ~205 for #2b.

---

## Edge cases spotted in current files

1. **Type name clash.** Top-level V1 `GoalRecord` and nested `DuoPlannerSchemaV2.GoalRecord` coexist. After the container switch, any remaining `FetchDescriptor<GoalRecord>()` hits the V1 class and will not see V2 rows. Tests and adapters must use the nested type (or a file-private typealias).
2. **V1 default `statusRaw`.** V1 `GoalRecord` defaults to `GoalStatus.active.rawValue`. After PR #1a that alias is `.toDo`, so **new** V1 inserts write `"toDo"`, not `"active"`. The migration test must assign legacy strings explicitly.
3. **Lightweight migration does not rewrite strings.** Old rows keep `active`/`completed`/`archived` until the next repository save. Reads must map; writes must emit v2 raw values.
4. **Default `deleteSubtree`.** Protocol extension deletes one id at a time (N saves) and never touches tasks. The SwiftData adapter must override it.
5. **`GoalRecord.tasks` delete rule is `.nullify`.** Explicit unlink before delete still belongs in the repository so the surviving-task rule does not depend on SwiftData cascade timing.
6. **`RolloverService.apply` after auto-rollover.** Flow D7 runs after goals have already moved to today, so `rolloverCandidates` is empty. `apply` must load by id (GoalRepository or a store fetch), not by re-querying candidates.
7. **Day→Day children vs rollover.** See approach item 5.
8. **`SpreadSession.toggle` still uses `.completed` / `.active`.** Aliases keep that compiling; no view work in this slice.
9. **Existing tests omit `migrationPlan`.** After the live schema becomes V2, every V2 `ModelContainer` in tests must pass `DuoPlannerMigrationPlan`, matching `SchemaV2SmokeTests`.
10. **On-disk reopen.** Release the V1 container before opening V2 on the same URL; leftover WAL files otherwise flake.
11. **Task `today` filter is unspecified in core.** Proposed rule is above; confirm before #2b if a different rule is wanted.
12. **Linux CI cannot run SwiftData tests.** Migration and adapter tests run only on the macOS `app-macos` job. Core `RolloverService` tests must stay in `DuoPlannerCore`.

---

## Out of scope

4-tab shell, Goal/Task/Vision UI, D7 sheet, CloudKit container options, editing SchemaV1, third-party packages.

## Gate

Wait for go-ahead. Preferred build order: **#2a, then #2b**. No production or test code until that go-ahead.
