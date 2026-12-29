import SwiftUI
import UIKit
import DuoPlannerCore

struct TodayRolloverReviewSheet: View {
    var period: PeriodKey
    var session: SpreadSession
    @Bindable var router: PlannerRouter
    @State private var ownChoices: [UUID: RolloverChoice] = [:]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if pending.isEmpty {
                        Text("Nothing to review").font(.body.weight(.semibold)).frame(maxWidth: .infinity).padding(.top, 24)
                        manualCheck
                    } else {
                        headerCard
                        section("UNFINISHED PAST-DUE GOALS", TodayRolloverCopy.itemCount(pending.count))
                        ForEach(displayOrder) { goalCard($0) }
                        section("ROLLOVER SUMMARY", "Rollup Impact")
                        summaryCard
                        cancelledNote
                        manualCheck
                        Button(TodayRolloverCopy.applyTitle(pending.count)) { apply(ownChoices) }
                            .font(.body.weight(.semibold)).foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(TodayInk.accent, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .accessibilityIdentifier("today-rollover-apply")
                            .todayMeasured("today-rollover-apply")
                    }
                    if let message = session.lastErrorMessage { Text(message).font(.caption).foregroundStyle(TodayInk.tertiary) }
                }.padding(.horizontal, 16).padding(.vertical, 16)
            }
            .background(Color(red: 0xF7 / 255, green: 0xF5 / 255, blue: 0xF0 / 255))
            .navigationTitle("Rollover Review").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !pending.isEmpty {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { router.dismissSheet() }.foregroundStyle(TodayInk.accent) }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { pending.isEmpty ? router.dismissSheet() : apply(ownChoices) }.fontWeight(.semibold).foregroundStyle(TodayInk.accent)
                }
            }
        }
        .accessibilityIdentifier("today-rollover-sheet").todayMeasured("today-rollover-sheet")
    }

    private var pending: [Goal] { RolloverPlanner.pendingReview(in: session.catalog, today: period) }
    private var resolved: [UUID: RolloverChoice] { RolloverReviewResolver.resolvedChoices(pending: pending, ownChoices: ownChoices) }

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "clock.arrow.circlepath").foregroundStyle(TodayInk.secondary).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(TodayRolloverCopy.unfinishedTitle(pending.count)).font(.body.weight(.semibold)).foregroundStyle(TodayInk.primary)
                    Text("Auto-rolled to Today on day open · Manual rollover ready anytime")
                        .font(.footnote).foregroundStyle(TodayInk.secondary)
                }
                Spacer(minLength: 8)
                if !typeSize.isAccessibilitySize { keepAll }
            }
            if typeSize.isAccessibilitySize { keepAll.frame(maxWidth: .infinity) }
        }
        .padding(16).background(TodayRolloverInk.quietFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var keepAll: some View {
        Button("Keep All Today") { apply(Dictionary(uniqueKeysWithValues: pending.map { ($0.id, .keepToday) })) }
            .font(.subheadline.weight(.semibold)).foregroundStyle(TodayInk.accent)
            .padding(.horizontal, 12).frame(minHeight: 44)
            .background(Color(red: 0xEF / 255, green: 0xF6 / 255, blue: 0xFF / 255), in: RoundedRectangle(cornerRadius: 12))
            .accessibilityIdentifier("today-rollover-keep-all")
    }

    private func section(_ title: String, _ trailing: String) -> some View {
        HStack { Text(title); Spacer(); Text(trailing) }.font(.caption.weight(.semibold)).foregroundStyle(TodayInk.secondary)
    }

    private func goalCard(_ goal: Goal) -> some View {
        let parent = goal.parentID.flatMap { id in pending.first { $0.id == id } }
        return VStack(alignment: .leading, spacing: 8) {
            meta(goal)
            Text(goal.title).font(.body.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
            if let parent {
                Label("Sub-goal of \(parent.title)", systemImage: "arrow.turn.down.right")
                    .font(.footnote).foregroundStyle(TodayInk.secondary)
            } else if let path = path(goal) {
                Label(path, systemImage: "list.bullet.indent").font(.footnote).foregroundStyle(TodayInk.tertiary)
            }
            choices(goal)
            if parent != nil { Text(caption(goal, parent: parent)).font(.footnote).foregroundStyle(TodayInk.secondary) }
        }
        .padding(EdgeInsets(top: 16, leading: parent == nil ? 16 : 32, bottom: 16, trailing: 16))
        .todayCard()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("today-rollover-goal-\(goal.id.uuidString)")
        .todayMeasured("today-rollover-goal-\(goal.id.uuidString)")
    }

    private func meta(_ goal: Goal) -> some View {
        HStack(spacing: 6) {
            if let from = goal.rolledOverFromPeriodKey { Text(TodayRolloverCopy.fromDay(from)); Text("·") }
            Image(systemName: TodayInk.symbol(goal.status)); Text(TodayInk.statusName(goal.status))
            Spacer(minLength: 8)
            if let domain = GoalCascade.resolvedDomain(of: goal.id, in: session.catalog) {
                let colors = TodayInk.domain(domain)
                Text(domain.rawValue.capitalized).font(.caption.weight(.semibold)).foregroundStyle(colors.text)
                    .padding(.horizontal, 8).padding(.vertical, 4).background(colors.fill, in: Capsule())
            }
        }.font(.caption).foregroundStyle(TodayInk.secondary)
    }

    private func choices(_ goal: Goal) -> some View {
        let selected = resolved[goal.id] ?? .keepToday
        let buttons = [RolloverChoice.keepToday, .tomorrow, .cancel].map { choice in
            Button { tap(goal, choice) } label: {
                HStack(spacing: 4) {
                    if selected == choice { Image(systemName: "checkmark") }
                    Text(choice == .keepToday ? "Keep Today" : choice == .tomorrow ? "Tomorrow" : "Cancel Goal").lineLimit(1)
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(selected == choice ? Color.white : TodayInk.primary)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(selected == choice ? TodayInk.accent : Color.white, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(selected == choice ? Color.clear : TodayInk.hairline, lineWidth: 1))
            }
            .buttonStyle(.plain).accessibilityAddTraits(selected == choice ? .isSelected : [])
            .todayMeasured("today-rollover-choice-\(choice.rawValue)")
        }
        return Group {
            if typeSize.isAccessibilitySize { VStack(spacing: 8) { ForEach(0..<3, id: \.self) { buttons[$0] } } }
            else { HStack(spacing: 4) { ForEach(0..<3, id: \.self) { buttons[$0] } } }
        }
    }

    private var summaryCard: some View {
        let values = pending.map { resolved[$0.id] ?? .keepToday }
        return VStack(spacing: 0) {
            row("Keeping for Today", values.filter { $0 == .keepToday }.count, TodayInk.accent)
            TodayInk.hairline.frame(height: 1)
            row("Moving to Tomorrow", values.filter { $0 == .tomorrow }.count, TodayInk.primary)
            TodayInk.hairline.frame(height: 1)
            row("Marking Cancelled", values.filter { $0 == .cancel }.count, TodayInk.tertiary)
        }.padding(16).todayCard().accessibilityIdentifier("today-rollover-summary")
    }

    private func row(_ title: String, _ count: Int, _ dot: Color) -> some View {
        HStack { Circle().fill(dot).frame(width: 8, height: 8); Text(title); Spacer(); Text(TodayRolloverCopy.goalCount(count)).foregroundStyle(TodayInk.secondary) }
            .padding(.vertical, 8)
    }

    private var cancelledNote: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "leaf").font(.body).foregroundStyle(TodayInk.complete).accessibilityHidden(true)
            Text("Cancelled goals stay in your history but are excluded from active progress rollups — dropping what no longer matters never penalizes your parent goals.")
                .font(.subheadline).foregroundStyle(TodayInk.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var manualCheck: some View {
        Button { Task { await session.load(period: period) } } label: {
            HStack(spacing: 8) {
                Image(systemName: "arrow.triangle.2.circlepath").font(.body).foregroundStyle(TodayInk.accent).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Run Manual Rollover Check").font(.body.weight(.semibold)).foregroundStyle(TodayInk.primary)
                    if let checked = session.lastRolloverCheckedAt {
                        Text(TodayRolloverCopy.lastChecked(checked)).font(.footnote).foregroundStyle(TodayInk.secondary)
                    }
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(TodayInk.tertiary).accessibilityHidden(true)
                }.frame(minHeight: 44)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("today-rollover-manual-check")
        .todayMeasured("today-rollover-manual-check")
    }

    private var displayOrder: [Goal] {
        let ids = Set(pending.map(\.id))
        func kids(_ id: UUID?) -> [Goal] {
            pending.filter { id == nil ? ($0.parentID == nil || !ids.contains($0.parentID!)) : $0.parentID == id }
                .sorted(by: GoalCascade.ordered)
        }
        func walk(_ goal: Goal) -> [Goal] { [goal] + kids(goal.id).flatMap(walk) }
        return kids(nil).flatMap(walk)
    }

    private func caption(_ goal: Goal, parent: Goal?) -> String {
        if ownChoices[goal.id] != nil { return "Your choice" }
        if let parent, resolved[parent.id] == .cancel { return "Not cancelled with its parent" }
        return "Following parent goal"
    }

    private func path(_ goal: Goal) -> String? {
        let ancestors = GoalCascade.ancestors(of: goal.id, in: session.catalog).reversed()
        return ancestors.isEmpty ? nil : ancestors.map { "\(TodayInk.levelName($0)): \($0.title)" }.joined(separator: " › ")
    }

    private func tap(_ goal: Goal, _ choice: RolloverChoice) {
        ownChoices[goal.id] = choice
        let count = pending.filter {
            $0.id != goal.id && ownChoices[$0.id] == nil && GoalCascade.ancestors(of: $0.id, in: pending).contains { $0.id == goal.id }
        }.count
        if let text = TodayRolloverCopy.followAnnouncement(choice: resolved[goal.id] ?? choice, count: count) {
            UIAccessibility.post(notification: .announcement, argument: text)
        }
    }

    private func apply(_ choices: [UUID: RolloverChoice]) {
        Task { await session.applyReview(choices, period: period); if session.lastErrorMessage != SpreadSession.applyReviewErrorMessage { router.dismissSheet() } }
    }
}

