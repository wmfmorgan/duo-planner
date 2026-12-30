import SwiftUI
import DuoPlannerCore

struct PlannerSettingsView: View {
    var session: SpreadSession?
    var period: PeriodKey

    var body: some View {
        List {
            if let session {
                NavigationLink {
                    ReminderListPickerView(
                        session: session,
                        period: period,
                        presentation: .pushed
                    )
                } label: {
                    TodayCopy.text("Reminders")
                        .font(.body)
                        .foregroundStyle(TodayInk.primary)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
                .accessibilityIdentifier("settings-reminders")
                .todayMeasured("settings-reminders")
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("planner-settings")
        .todayMeasured("planner-settings")
    }
}
