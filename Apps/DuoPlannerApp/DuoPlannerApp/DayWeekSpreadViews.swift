import SwiftUI
import DuoPlannerCore

struct DayWeekLeftPane: View {
    var period: PeriodKey
    var session: SpreadSession
    var router: PlannerRouter

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            calendarBody
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(8)
        .background(.thinMaterial)
    }

    @ViewBuilder
    private var calendarBody: some View {
        switch session.authStatus {
        case .notDetermined:
            Button("Connect Calendar") {
                Task { await session.connectCalendar(period: period) }
            }
            .accessibilityIdentifier("connect-calendar")
        case .authorized:
            if period.level == .day {
                ForEach(session.events) { event in
                    Text(event.isAllDay ? "All day · \(event.title)" : event.title)
                }
            } else {
                ForEach(period.containedDays(), id: \.self) { day in
                    let dayEvents = session.events(on: day)
                    Button {
                        router.jump(to: day)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(day.rawValue) · \(dayEvents.count)")
                            if let highlight = dayEvents.first { Text(highlight.title).font(.caption) }
                        }
                    }
                }
            }
        case .denied, .restricted, .writeOnly:
            Text("Calendar display is read-only and unavailable without full read access. Goals stay usable.")
                .accessibilityIdentifier("calendar-fallback")
        }
    }
}

struct SpreadGoalsPane: View {
    var period: PeriodKey
    var session: SpreadSession
    var router: PlannerRouter

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(session.goals) { goal in
                HStack {
                    Button(goal.status == .completed ? "Done" : "Open") {
                        Task { await session.toggle(goal, period: period) }
                    }
                    Button(goal.title) { router.openGoal(goal) }
                    if period.level == .week {
                        Text("\(Int((session.progressByGoal[goal.id] ?? 0) * 100))%")
                    }
                }
            }
            HStack {
                TextField("New goal", text: Bindable(session).draftTitle)
                Button("Add") { Task { await session.addGoal(period: period) } }
            }
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(8)
        .background(.thinMaterial)
    }
}
