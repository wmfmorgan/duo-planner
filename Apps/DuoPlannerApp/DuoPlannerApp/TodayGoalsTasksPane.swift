import SwiftUI
import DuoPlannerCore

struct TodayGoalsTasksPane: View {
    var period: PeriodKey
    var session: SpreadSession
    var taskRepository: any TaskRepository
    @Environment(\.displayPosture) private var posture
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.todayEmbedsInParentScroll) private var embedsInParentScroll
    @Environment(\.todayOpenRollover) private var openRollover
    @State private var tasks: [TaskItem] = []
    @State private var taskError: String?
    @State private var doneHaptic = 0
    @State private var statusHaptic = 0
    static let loadTasksErrorMessage = "Couldn't load today's tasks."

    var body: some View {
        Group {
            if embedsInParentScroll {
                VStack(alignment: .leading, spacing: 12) { paneLead; sections }
            } else if stacked {
                VStack(alignment: .leading, spacing: 12) { paneLead; ScrollView { sections } }
            } else {
                ScrollView { VStack(alignment: .leading, spacing: 12) { paneLead; sections } }
                    .scrollIndicators(posture == .folded ? .hidden : .automatic)
            }
        }
        .sensoryFeedback(.success, trigger: doneHaptic)
        .sensoryFeedback(.selection, trigger: statusHaptic)
        .task(id: period) { await loadTasks() }
    }

    private var stacked: Bool {
        if case .unfolded(let layout) = posture { return layout.axis == .stacked }
        return false
    }

    private var showsRolloverBanner: Bool {
        posture != .folded && session.pendingReviewCount > 0
    }

    @ViewBuilder private var paneLead: some View {
        if showsRolloverBanner {
            TodayRolloverBanner(count: session.pendingReviewCount, onReview: openRollover)
        }
        quickAdd
    }

    private var sections: some View {
        VStack(alignment: .leading, spacing: 20) {
            goalsSection
            tasksSection
            if let message = session.lastErrorMessage {
                Text(message).font(.caption).foregroundStyle(TodayInk.tertiary)
            }
        }
    }

    private var quickAdd: some View {
        HStack(spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "plus").foregroundStyle(TodayInk.accent)
                TextField("Add today's goal…", text: Bindable(session).draftTitle)
                    .onSubmit { Task { await session.addGoal(period: period) } }
                    .accessibilityIdentifier("today-quick-add-field")
            }
            .padding(.horizontal, 6).frame(minHeight: 44).frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            Button("Add") { Task { await session.addGoal(period: period) } }
                .font(.body.weight(.semibold)).foregroundStyle(.white)
                .frame(minWidth: 44, minHeight: 44).padding(.horizontal, 8)
                .background(TodayInk.accent, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityIdentifier("today-quick-add-button").todayMeasured("today-quick-add-button")
        }
        .padding(16).todayCard().accessibilityIdentifier("today-quick-add").todayMeasured("today-quick-add")
    }

    private var goalsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionHeader("TODAY'S GOALS (\(session.goals.count))", id: "today-goals-header")
            VStack(alignment: .leading, spacing: 0) {
                if session.goals.isEmpty {
                    emptyCopy("No goals for today yet.").todayMeasured("today-goals-empty")
                }
                ForEach(Array(session.goals.enumerated()), id: \.element.id) { index, goal in
                    if index > 0 { TodayInk.hairline.frame(height: 1) }
                    goalRow(goal)
                }
            }
            .padding(16).todayCard().accessibilityIdentifier("today-goals-card").todayMeasured("today-goals-card")
        }
    }

    private var tasksSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                sectionHeader("TODAY'S TASKS (\(tasks.count))", id: "today-tasks-header")
                Spacer()
                Text("View only").font(.caption.weight(.semibold)).foregroundStyle(TodayInk.tertiary)
            }
            VStack(alignment: .leading, spacing: 0) {
                if let taskError {
                    Text(taskError).font(.caption).foregroundStyle(TodayInk.tertiary)
                } else if tasks.isEmpty {
                    emptyCopy("No tasks for today.").todayMeasured("today-tasks-empty")
                }
                ForEach(Array(tasks.enumerated()), id: \.element.id) { index, task in
                    if index > 0 { TodayInk.hairline.frame(height: 1) }
                    taskRow(task)
                }
            }
            .padding(16).todayCard().accessibilityIdentifier("today-tasks-card").todayMeasured("today-tasks-card")
        }
    }

    private func goalRow(_ goal: Goal) -> some View {
        let progress = session.progressByGoal[goal.id] ?? GoalCascade.progress(for: goal.id, in: session.catalog)
        let descendants = GoalCascade.descendants(of: goal.id, in: session.catalog)
        let cancelled = descendants.filter { $0.status == .cancelled }.count
        let domain = GoalCascade.resolvedDomain(of: goal.id, in: session.catalog)
        return HStack(alignment: .top, spacing: 8) {
            statusMenu(goal)
            VStack(alignment: .leading, spacing: 6) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) { goalTitle(goal); Spacer(minLength: 8); domainPill(domain, goalID: goal.id) }
                    VStack(alignment: .leading, spacing: 4) { goalTitle(goal); domainPill(domain, goalID: goal.id) }
                }
                if let path = ancestorPath(goal) {
                    Text(path).font(.footnote).foregroundStyle(TodayInk.tertiary).fixedSize(horizontal: false, vertical: true)
                }
                if goal.status != .cancelled { progressLine(goal: goal, progress: progress, descendants: descendants, cancelled: cancelled) }
                if goal.status == .cancelled { Text("Excluded from rollup").font(.footnote).foregroundStyle(TodayInk.tertiary) }
            }
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(goalLabel(goal, progress: progress, descendants: descendants, domain: domain))
        .accessibilityAction(named: "Mark To Do") { Task { await apply(goal, .toDo) } }
        .accessibilityAction(named: "Mark Doing") { Task { await apply(goal, .doing) } }
        .accessibilityAction(named: "Mark Done") { Task { await apply(goal, .done) } }
        .accessibilityAction(named: "Mark Cancelled") { Task { await apply(goal, .cancelled) } }
        .accessibilityIdentifier("today-goal-row-\(goal.id.uuidString)").todayMeasured("today-goal-row-\(goal.id.uuidString)")
    }

    private func goalTitle(_ goal: Goal) -> some View {
        Text(goal.title).font(.body.weight(.medium))
            .foregroundStyle(goal.status == .cancelled ? TodayInk.tertiary : TodayInk.primary)
            .strikethrough(goal.status == .cancelled, color: TodayInk.tertiary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func statusMenu(_ goal: Goal) -> some View {
        Menu {
            ForEach(GoalStatus.allCases, id: \.self) { status in
                Button(TodayInk.statusName(status)) { Task { await apply(goal, status) } }
            }
        } label: {
            Image(systemName: TodayInk.symbol(goal.status)).font(.system(size: 22))
                .foregroundStyle(TodayInk.statusTint(goal.status))
                .frame(width: 22, height: 22).frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
        } primaryAction: {
            Task { await apply(goal, goal.status == .done || goal.status == .cancelled ? .toDo : .done) }
        }
        .offset(y: -11)
        .accessibilityIdentifier("today-goal-status-\(goal.id.uuidString)").todayMeasured("today-goal-status-\(goal.id.uuidString)")
    }

    @ViewBuilder private func domainPill(_ domain: LifeDomain?, goalID: UUID) -> some View {
        if let domain {
            let colors = TodayInk.domain(domain)
            Text(domain.rawValue.capitalized).font(.caption.weight(.semibold)).foregroundStyle(colors.text)
                .padding(.horizontal, 8).padding(.vertical, 4).background(colors.fill, in: Capsule())
                .accessibilityIdentifier("today-goal-domain-\(goalID.uuidString)").todayMeasured("today-goal-domain-\(goalID.uuidString)")
        }
    }

    @ViewBuilder
    private func progressLine(goal: Goal, progress: Double, descendants: [Goal], cancelled: Int) -> some View {
        let active = descendants.filter { $0.status != .cancelled }
        let done = active.filter { $0.status == .done }.count
        let percent = Int((progress * 100).rounded())
        let caption = active.isEmpty ? "\(percent)%" : "\(done)/\(active.count) · \(percent)%"
        let bar = progressBar(progress, goalID: goal.id)
        let label = Text(caption).font(.footnote).monospacedDigit().foregroundStyle(TodayInk.secondary)
        VStack(alignment: .leading, spacing: 4) {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) { bar; label }
            } else {
                HStack(spacing: 8) { bar; label }
            }
            if cancelled > 0 {
                Text("\(cancelled) cancelled excluded").font(.footnote).foregroundStyle(TodayInk.tertiary)
            }
        }
    }

    private func progressBar(_ progress: Double, goalID: UUID) -> some View {
        let clamped = min(1, max(0, progress))
        return GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(TodayInk.hairline)
                Capsule().fill(clamped >= 1 ? TodayInk.complete : TodayInk.accent)
                    .frame(width: proxy.size.width * clamped)
            }
        }
        .frame(height: 6)
        .accessibilityIdentifier("today-goal-progress-\(goalID.uuidString)").todayMeasured("today-goal-progress-\(goalID.uuidString)")
    }

    private func taskRow(_ task: TaskItem) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(task.title).font(.body.weight(.medium))
                .foregroundStyle(task.status == .cancelled ? TodayInk.tertiary : TodayInk.primary)
                .strikethrough(task.status == .cancelled, color: TodayInk.tertiary)
                .fixedSize(horizontal: false, vertical: true)
            Text(TodayInk.statusName(task.status)).font(.footnote).foregroundStyle(TodayInk.tertiary)
            if let id = task.goalID, let title = session.catalog.first(where: { $0.id == id })?.title {
                Text("Linked: \(title)").font(.caption.weight(.semibold)).foregroundStyle(TodayInk.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.taskAccessibilityLabel(task))
        .accessibilityIdentifier("today-task-row-\(task.id.uuidString)").todayMeasured("today-task-row-\(task.id.uuidString)")
    }

    private func ancestorPath(_ goal: Goal) -> String? {
        let ancestors = GoalCascade.ancestors(of: goal.id, in: session.catalog).reversed()
        guard !ancestors.isEmpty else { return nil }
        return ancestors.map { "\(TodayInk.levelName($0)): \($0.title)" }.joined(separator: " › ")
    }

    private func goalLabel(_ goal: Goal, progress: Double, descendants: [Goal], domain: LifeDomain?) -> String {
        let kids = descendants.filter { $0.status != .cancelled }
        let done = kids.isEmpty ? (goal.status == .done ? 1 : 0) : kids.filter { $0.status == .done }.count
        let active = kids.isEmpty ? (goal.status == .cancelled ? 0 : 1) : kids.count
        let domainText = domain.map { "\($0.rawValue.capitalized) domain, " } ?? ""
        return "\(goal.title), \(TodayInk.levelName(goal)) goal, \(domainText)status \(TodayInk.statusName(goal.status)), \(Int((progress * 100).rounded()))% complete, \(done) of \(active) active steps done"
    }

    private func apply(_ goal: Goal, _ status: GoalStatus) async {
        let previous = goal.status
        await session.setStatus(goal, to: status, period: period)
        guard session.lastErrorMessage == nil, previous != status else { return }
        if status == .done { doneHaptic += 1 } else { statusHaptic += 1 }
    }

    private func loadTasks() async {
        do {
            tasks = try await taskRepository.tasks(matching: .today, today: period)
            taskError = nil
        } catch {
            taskError = Self.loadTasksErrorMessage
        }
    }

    static func taskAccessibilityLabel(_ task: TaskItem) -> String {
        "\(task.title), task, status \(TodayInk.statusName(task.status))"
    }

    private func sectionHeader(_ text: String, id: String) -> some View {
        Text(text).font(.caption.weight(.semibold)).tracking(0.7).foregroundStyle(TodayInk.secondary)
            .accessibilityIdentifier(id).todayMeasured(id)
    }

    private func emptyCopy(_ text: String) -> some View {
        Text(text).font(.subheadline).foregroundStyle(TodayInk.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

enum TodayInk {
    static let primary = Color(red: 0x1C / 255, green: 0x19 / 255, blue: 0x17 / 255)
    static let secondary = Color(red: 0x57 / 255, green: 0x53 / 255, blue: 0x4E / 255)
    static let tertiary = Color(red: 0x6B / 255, green: 0x65 / 255, blue: 0x5F / 255)
    static let accent = Color(red: 0x1D / 255, green: 0x4E / 255, blue: 0xD8 / 255)
    static let complete = Color(red: 0x15 / 255, green: 0x80 / 255, blue: 0x3D / 255)
    static let hairline = Color(red: 0xE6 / 255, green: 0xE1 / 255, blue: 0xD8 / 255)
    static let bannerFill = Color(red: 0xFE / 255, green: 0xF3 / 255, blue: 0xC7 / 255)
    static let bannerBorder = Color(red: 0xFD / 255, green: 0xE6 / 255, blue: 0x8A / 255)

    static func statusName(_ status: GoalStatus) -> String {
        switch status {
        case .toDo: "To Do"
        case .doing: "Doing"
        case .done: "Done"
        case .cancelled: "Cancelled"
        }
    }

    static func symbol(_ status: GoalStatus) -> String {
        switch status {
        case .toDo: "circle"
        case .doing: "circle.lefthalf.filled"
        case .done: "checkmark.circle.fill"
        case .cancelled: "minus.circle"
        }
    }

    static func statusTint(_ status: GoalStatus) -> Color {
        switch status {
        case .toDo: c(0x44403C)
        case .doing: accent
        case .done: complete
        case .cancelled: tertiary
        }
    }

    static func domain(_ domain: LifeDomain) -> (text: Color, fill: Color) {
        switch domain {
        case .marital: (c(0x9D174D), c(0xFCE7F3))
        case .social: (c(0x92400E), c(0xFEF3C7))
        case .career: (c(0x1D4ED8), c(0xDBEAFE))
        case .family: (c(0x0F766E), c(0xCCFBF1))
        case .health: (c(0x15803D), c(0xDCFCE7))
        case .recreation: (c(0x9A3412), c(0xFFEDD5))
        case .spiritual: (c(0x6D28D9), c(0xEDE9FE))
        case .financial: (c(0x3F6212), c(0xECFCCB))
        }
    }

    static func levelName(_ goal: Goal) -> String {
        if goal.level == .quarter, let q = goal.periodKey.rawValue.split(separator: "Q").last { return "Q\(q)" }
        return goal.level.rawValue.capitalized
    }

    private static func c(_ hex: Int) -> Color {
        Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

#if DEBUG
struct TodayFramePreferenceKey: PreferenceKey {
    static let defaultValue: [String: CGRect] = [:]
    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}
#endif

extension View {
    func todayCard() -> some View {
        background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(TodayInk.hairline, lineWidth: 1))
    }


    @ViewBuilder
    func todayMeasured(_ id: String) -> some View {
        #if DEBUG
        background(GeometryReader { proxy in
            Color.clear.preference(key: TodayFramePreferenceKey.self, value: [id: proxy.frame(in: .global)])
        })
        #else
        self
        #endif
    }
}
