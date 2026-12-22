import SwiftUI
import DuoPlannerCore

struct HigherLevelLeftPane: View {
    var session: SpreadSession
    var router: PlannerRouter

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(session.childSummaries) { summary in
                Button {
                    router.jump(to: summary.period)
                } label: {
                    Text("\(summary.period.rawValue) · \(summary.goalCount) · \(Int(summary.progress * 100))%")
                }
            }
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(8)
        .background(.thinMaterial)
    }
}
