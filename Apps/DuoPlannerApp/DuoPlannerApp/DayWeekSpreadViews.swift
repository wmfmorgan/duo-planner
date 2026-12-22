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
            if !session.cascadeGoals.isEmpty {
                ForEach(session.cascadeGoals) { goal in
                    Button("\(goal.periodKey.rawValue) · \(goal.title)") { router.openGoal(goal) }
                        .font(.caption)
                }
            }
            ForEach(session.goals) { goal in
                HStack {
                    Button(goal.status == .completed ? "Done" : "Open") {
                        Task { await session.toggle(goal, period: period) }
                    }
                    Button(goal.title) { router.openGoal(goal) }
                    if period.level != .day {
                        Text("\(Int((session.progressByGoal[goal.id] ?? 0) * 100))%")
                    }
                    if period.level != .life {
                        Menu("Pin") {
                            Button("None") { Task { await session.pin(goal, to: nil, period: period) } }
                            ForEach(session.parentCandidates(for: goal)) { parent in
                                Button(parent.title) { Task { await session.pin(goal, to: parent.id, period: period) } }
                            }
                        }
                    }
                }
            }
            HStack {
                TextField("New goal", text: Bindable(session).draftTitle)
                Button("Add") { Task { await session.addGoal(period: period) } }
            }
            if let message = session.lastErrorMessage { Text(message).font(.caption) }
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(8)
        .background(.thinMaterial)
    }
}
