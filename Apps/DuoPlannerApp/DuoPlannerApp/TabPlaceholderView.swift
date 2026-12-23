import SwiftUI
import DuoPlannerCore

struct TabPlaceholderView: View {
    var tab: PlannerTab
    @Environment(\.displayPosture) private var posture

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text(tab.title)
                    .font(.title.bold())
                    .foregroundStyle(Self.titleInk)
                Text(Self.copy(for: tab))
                    .font(.body)
                    .foregroundStyle(Self.secondaryInk)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, posture == .folded ? 20 : 24)
            .padding(.vertical, 20)
        }
        .background(Self.canvas.ignoresSafeArea())
    }

    static func copy(for tab: PlannerTab) -> String {
        switch tab {
        case .today: ""
        case .goals: "Your goals will show here."
        case .tasks: "Your tasks will show here."
        case .vision: "Your vision and reflections will show here."
        }
    }

    private static let canvas = Color(red: 0xF7 / 255, green: 0xF5 / 255, blue: 0xF0 / 255)
    private static let titleInk = Color(red: 0x1C / 255, green: 0x19 / 255, blue: 0x17 / 255)
    private static let secondaryInk = Color(red: 0x57 / 255, green: 0x53 / 255, blue: 0x4E / 255)
}
