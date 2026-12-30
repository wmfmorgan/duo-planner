import SwiftUI
import UIKit
import DuoPlannerCore

struct TodayGoalsTasksPane: View {
    var period: PeriodKey
    var session: SpreadSession
    var taskRepository: any TaskRepository
    @Environment(\.displayPosture) private var posture
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.todayRequestedTypeSize) private var requestedTypeSize
    @Environment(\.todayNarrowTwoPane) private var narrowTwoPane
    @Environment(\.todayEmbedsInParentScroll) private var embedsInParentScroll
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
            TodayRolloverBanner(count: session.pendingReviewCount)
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
            if showsQuietRolloverRow {
                TodayRolloverCountLabel(count: 0, style: .quiet)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var requestedAX: Bool { (requestedTypeSize ?? dynamicTypeSize).isAccessibilitySize }

    private var showsQuietRolloverRow: Bool {
        narrowTwoPane && requestedAX && session.pendingReviewCount == 0
    }

    private var quickAddPlaceholder: String { narrowTwoPane ? "Add goal" : "Add today's goal…" }

    private var quickAddField: some View {
        HStack(alignment: .center, spacing: narrowTwoPane ? 4 : 6) {
            Image(systemName: "plus").foregroundStyle(TodayInk.accent)
            ZStack(alignment: .leading) {
                if session.draftTitle.isEmpty {
                    Text(quickAddPlaceholder)
                        .foregroundStyle(TodayInk.tertiary)
                        .lineLimit(narrowTwoPane && requestedAX ? 2 : 1)
                        .fixedSize(horizontal: false, vertical: true)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                TextField("", text: Bindable(session).draftTitle)
                    .lineLimit(narrowTwoPane && requestedAX ? 2 : 1)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                    .onSubmit { Task { await session.addGoal(period: period) } }
                    .accessibilityLabel("Add today's goal")
                    .accessibilityIdentifier("today-quick-add-field")
                    .todayMeasured("today-quick-add-field")
            }
        }
        .padding(.horizontal, narrowTwoPane ? 4 : 6).frame(minHeight: 44).frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .layoutPriority(narrowTwoPane ? 1 : 0)
    }

    private var quickAddButton: some View {
        Button { Task { await session.addGoal(period: period) } } label: {
            TodayCopy.text("Add").font(.body.weight(.semibold)).foregroundStyle(.white)
        }
            .accessibilityLabel("Add goal")
            .frame(minWidth: 44, minHeight: 44).padding(.horizontal, 8)
            .background(TodayInk.accent, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .fixedSize()
            .accessibilityIdentifier("today-quick-add-button").todayMeasured("today-quick-add-button")
    }

    private var quickAdd: some View {
        Group {
            if narrowTwoPane {
                VStack(alignment: .leading, spacing: 8) {
                    quickAddField
                    quickAddButton
                }
            } else {
                HStack(spacing: 6) {
                    quickAddField
                    quickAddButton
                }
            }
        }
        .padding(.horizontal, narrowTwoPane ? 8 : 16).padding(.vertical, 16).todayCard()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("today-quick-add").todayMeasured("today-quick-add")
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
            .padding(.horizontal, narrowTwoPane ? 12 : 16).padding(.vertical, 16).todayCard().accessibilityIdentifier("today-goals-card").todayMeasured("today-goals-card")
        }
    }

    private var tasksSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            if narrowTwoPane {
                VStack(alignment: .leading, spacing: 4) {
                    sectionHeader("TODAY'S TASKS (\(tasks.count))", id: "today-tasks-header")
                    TodayCopy.text("View only").font(.caption.weight(.semibold)).foregroundStyle(TodayInk.tertiary)
                }
            } else {
                HStack {
                    sectionHeader("TODAY'S TASKS (\(tasks.count))", id: "today-tasks-header")
                    Spacer()
                    TodayCopy.text("View only").font(.caption.weight(.semibold)).foregroundStyle(TodayInk.tertiary)
                }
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
        let title = HyphenatingTitle(text: goal.title, cancelled: goal.status == .cancelled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("today-goal-title-\(goal.id.uuidString)")
            .todayMeasured("today-goal-title-\(goal.id.uuidString)")
        let meta = ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 8) {
                domainPill(domain, goalID: goal.id)
                if goal.status != .cancelled {
                    progressLine(goal: goal, progress: progress, descendants: descendants, cancelled: cancelled)
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                domainPill(domain, goalID: goal.id)
                if goal.status != .cancelled {
                    progressLine(goal: goal, progress: progress, descendants: descendants, cancelled: cancelled)
                }
            }
        }
        return Group {
            if narrowTwoPane {
                VStack(alignment: .leading, spacing: 6) {
                    title.accessibilitySortPriority(4)
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .center, spacing: 8) {
                            statusMenu(goal).accessibilitySortPriority(3)
                            domainPill(domain, goalID: goal.id).accessibilitySortPriority(2)
                            if goal.status != .cancelled {
                                progressLine(goal: goal, progress: progress, descendants: descendants, cancelled: cancelled).accessibilitySortPriority(1)
                            }
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            statusMenu(goal).accessibilitySortPriority(3)
                            domainPill(domain, goalID: goal.id).accessibilitySortPriority(2)
                            if goal.status != .cancelled {
                                progressLine(goal: goal, progress: progress, descendants: descendants, cancelled: cancelled).accessibilitySortPriority(1)
                            }
                        }
                    }
                    goalExtras(goal)
                }
            } else {
                HStack(alignment: .top, spacing: 8) {
                    statusMenu(goal)
                    VStack(alignment: .leading, spacing: 6) {
                        title
                        meta
                        goalExtras(goal)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 8)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(goalLabel(goal, progress: progress, descendants: descendants, domain: domain))
        .accessibilityAction(named: "Mark To Do") { Task { await apply(goal, .toDo) } }
        .accessibilityAction(named: "Mark Doing") { Task { await apply(goal, .doing) } }
        .accessibilityAction(named: "Mark Done") { Task { await apply(goal, .done) } }
        .accessibilityAction(named: "Mark Cancelled") { Task { await apply(goal, .cancelled) } }
        .accessibilityIdentifier("today-goal-row-\(goal.id.uuidString)").todayMeasured("today-goal-row-\(goal.id.uuidString)")
    }

    @ViewBuilder private func goalExtras(_ goal: Goal) -> some View {
        if let path = ancestorPath(goal) {
            Text(path).font(.footnote).foregroundStyle(TodayInk.tertiary).fixedSize(horizontal: false, vertical: true)
        }
        if goal.status == .cancelled { Text("Excluded from rollup").font(.footnote).foregroundStyle(TodayInk.tertiary) }
    }

    private func statusMenu(_ goal: Goal) -> some View {
        Menu {
            ForEach(GoalStatus.allCases, id: \.self) { status in
                Button(TodayInk.statusName(status)) { Task { await apply(goal, status) } }
            }
        } label: {
            Image(systemName: TodayInk.symbol(goal.status)).font(.system(size: 22))
                .foregroundStyle(TodayInk.statusTint(goal.status))
                .frame(width: 22, height: 22).frame(width: 44, height: 44).contentShape(Rectangle())
        } primaryAction: {
            Task { await apply(goal, goal.status == .done || goal.status == .cancelled ? .toDo : .done) }
        }
        .frame(width: 44, height: 44).offset(y: narrowTwoPane ? 0 : -11)
        .accessibilityIdentifier("today-goal-status-\(goal.id.uuidString)").todayMeasured("today-goal-status-\(goal.id.uuidString)")
    }

    @ViewBuilder private func domainPill(_ domain: LifeDomain?, goalID: UUID) -> some View {
        if let domain {
            let colors = TodayInk.domain(domain)
            TodayCopy.text(domain.rawValue.capitalized).font(.caption.weight(.semibold)).foregroundStyle(colors.text)
                .lineLimit(1).truncationMode(.tail).fixedSize(horizontal: true, vertical: false)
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
            .lineLimit(1).fixedSize(horizontal: true, vertical: false)
            .accessibilityIdentifier("today-goal-percent-\(goal.id.uuidString)").todayMeasured("today-goal-percent-\(goal.id.uuidString)")
        VStack(alignment: .leading, spacing: 4) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { bar; label }
                VStack(alignment: .leading, spacing: 4) { bar; label }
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
        .frame(minWidth: 36, maxWidth: .infinity)
        .frame(height: 6)
        .accessibilityIdentifier("today-goal-progress-\(goalID.uuidString)").todayMeasured("today-goal-progress-\(goalID.uuidString)")
    }

    private func taskRow(_ task: TaskItem) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            TodayCopy.userText(task.title).font(.body.weight(.medium))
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
        TodayCopy.text(text).font(.caption.weight(.semibold)).tracking(0.7).foregroundStyle(TodayInk.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier(id).todayMeasured(id)
    }

    private func emptyCopy(_ text: String) -> some View {
        TodayCopy.text(text).font(.subheadline).foregroundStyle(TodayInk.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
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

struct HyphenatingTitle: UIViewRepresentable {
    var text: String
    var cancelled: Bool
    var textStyle: UIFont.TextStyle = .body
    var lineLimit = 0
    func makeUIView(context: Context) -> UILabel {
        let label = UILabel()
        label.numberOfLines = lineLimit
        return label
    }
    func updateUIView(_ label: UILabel, context: Context) {
        label.numberOfLines = lineLimit
        let style = NSMutableParagraphStyle()
        style.hyphenationFactor = 1
        let size = UIFont.preferredFont(forTextStyle: textStyle, compatibleWith: label.traitCollection).pointSize
        label.attributedText = NSAttributedString(string: text, attributes: [
            .font: UIFont.systemFont(ofSize: size, weight: .medium),
            .paragraphStyle: style,
            .foregroundColor: UIColor(cancelled ? TodayInk.tertiary : TodayInk.primary),
            .strikethroughStyle: cancelled ? NSUnderlineStyle.single.rawValue : 0
        ])
        label.lineBreakMode = .byTruncatingTail
    }
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UILabel, context: Context) -> CGSize? {
        let width = proposal.width ?? 0
        let line = UIFont.preferredFont(forTextStyle: textStyle, compatibleWith: uiView.traitCollection).lineHeight
        let height = lineLimit > 0 ? CGFloat(lineLimit) * line : uiView.sizeThatFits(CGSize(width: width, height: 1000)).height
        return CGSize(width: width, height: height)
    }
}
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
