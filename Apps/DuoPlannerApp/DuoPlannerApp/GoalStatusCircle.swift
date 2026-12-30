import SwiftUI
import DuoPlannerCore

struct GoalStatusCircle: View {
    var status: GoalStatus
    var identifier: String
    var onPrimary: () -> Void
    var onSelect: (GoalStatus) -> Void

    var body: some View {
        Menu {
            ForEach(GoalStatus.allCases, id: \.self) { value in
                Button {
                    onSelect(value)
                } label: {
                    if value == status { Label(TodayInk.statusName(value), systemImage: "checkmark") }
                    else { Text(TodayInk.statusName(value)) }
                }
                .accessibilityLabel(TodayInk.statusName(value))
            }
        } label: {
            circleLabel
        } primaryAction: {
            onPrimary()
        }
        .frame(width: 44, height: 44)
        .accessibilityLabel("Status: \(TodayInk.statusName(status))")
        .accessibilityAction(named: "Mark To Do") { onSelect(.toDo) }
        .accessibilityAction(named: "Mark Doing") { onSelect(.doing) }
        .accessibilityAction(named: "Mark Done") { onSelect(.done) }
        .accessibilityAction(named: "Mark Cancelled") { onSelect(.cancelled) }
        .accessibilityIdentifier(identifier).todayMeasured(identifier)
    }

    private var circleLabel: some View {
        Image(systemName: TodayInk.symbol(status)).font(.system(size: 22)).foregroundStyle(TodayInk.statusTint(status))
            .frame(width: 22, height: 22).frame(width: 44, height: 44).contentShape(Rectangle()) // Inner 44×44 is required for off-center taps.
    }
}
