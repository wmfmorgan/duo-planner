import SwiftUI
import DuoPlannerCore

struct RootShellView: View {
    var router: PlannerRouter

    var body: some View {
        Text(router.activeSpread.rawValue)
            .accessibilityIdentifier("root-shell")
    }
}
