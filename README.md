# duo-planner

Native iOS 18.0+ planner for the foldable iPhone. Swift / SwiftUI. Zero third-party packages.

- `Packages/DuoPlannerCore` — pure Swift domain (`Foundation`, `Observation`)
- `Apps/DuoPlannerApp` — iOS app, SwiftData V1 schema, empty shell

```bash
make ci
```

`make ci` runs `swift test` on `DuoPlannerCore` and fails if core imports SwiftUI, SwiftData, CloudKit, UIKit, or EventKit.
