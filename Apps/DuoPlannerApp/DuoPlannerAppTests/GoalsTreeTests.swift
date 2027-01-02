import SwiftData
import SwiftUI
import Testing
import UIKit
import DuoPlannerCore
@testable import DuoPlannerApp

@MainActor
@Suite(.serialized)
struct GoalsTreeTests {
    @Test func outlinePinsIndentAndLevelLabelsForSeedShape() throws {
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        let year = try #require(PeriodKey(rawValue: "2026"))
        let quarter = try #require(PeriodKey(rawValue: "2026-Q2"))
        let life = Goal(title: "Seed Life", periodKey: .life, status: .doing)
        let yearGoal = Goal(title: "Seed Year", periodKey: year, parentID: life.id)
        let quarterGoal = Goal(title: "Seed Quarter", periodKey: quarter, parentID: yearGoal.id, status: .done)
        let skipped = Goal(title: "Seed Day", periodKey: day, parentID: quarterGoal.id, status: .cancelled)
        let parent = Goal(title: "Seed Day Parent", periodKey: day, sortOrder: 1)
        let child = Goal(title: "Seed Day Child", periodKey: day, parentID: parent.id, status: .doing)
        let rows = GoalTreeOutline.rows(in: [child, skipped, parent, quarterGoal, yearGoal, life])
        #expect(rows.map(\.goal.title) == [
            "Seed Life", "Seed Year", "Seed Quarter", "Seed Day", "Seed Day Parent", "Seed Day Child"
        ])
        #expect(rows.map(\.depth) == [0, 1, 2, 3, 0, 1])
        #expect(GoalTreeOutline.levelLabel(for: rows[5]) == "Day → Day")
        #expect(GoalTreeOutline.indent(depth: 2, narrow: false) == 32)
        #expect(GoalTreeOutline.indent(depth: 4, narrow: true) == 24)
        #expect(GoalTreeOutline.jumpIndex(for: .day, in: rows) == 3)
        #expect(GoalTreeOutline.jumpIndex(for: .month, in: rows) == nil)
    }

    @Test func twoPaneGoalsPinsPillAndCircleHitTargetsAndIndents() async throws {
        let fixture = try await makeGoalsFixture(size: CGSize(width: 1024, height: 768), posture: .unfolded(
            DisplayPosture.spreadLayout(contentBounds: CGRect(x: 0, y: 0, width: 1024, height: 768), division: nil)
        ))
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("goals-pane-title"))
        #expect(await fixture.waitUntilIdentifier("goals-pill-All"))
        #expect(await fixture.waitUntilIdentifier("goals-pill-Month"))
        let pill = try #require(fixture.measuredFrame("goals-pill-All"))
        #expect(pill.width >= 44 - 0.01 && pill.height >= 44 - 0.01)
        let monthPill = try #require(fixture.measuredFrame("goals-pill-Month"))
        #expect(monthPill.width > 44)
        #expect(monthPill.height >= 44 - 0.01)
        let year = try #require(fixture.session.catalog.first { $0.title == "Seed Year" })
        let day = try #require(fixture.session.catalog.first { $0.title == "Seed Day" })
        #expect(await fixture.waitUntilIdentifier("goals-status-\(year.id.uuidString)"))
        let circle = try #require(fixture.measuredFrame("goals-status-\(year.id.uuidString)"))
        #expect(circle.width >= 44 - 0.01 && circle.height >= 44 - 0.01)
        let yearRow = try #require(fixture.measuredFrame("goals-tree-row-\(year.id.uuidString)"))
        let dayRow = try #require(fixture.measuredFrame("goals-tree-row-\(day.id.uuidString)"))
        let life = try #require(fixture.session.catalog.first { $0.title == "Seed Life" })
        let lifeRow = try #require(fixture.measuredFrame("goals-tree-row-\(life.id.uuidString)"))
        #expect(yearRow.minX >= lifeRow.minX + 16 - 1)
        #expect(dayRow.minX >= lifeRow.minX + 48 - 1)
        #expect(fixture.measuredFrame("goals-select-placeholder") != nil)
    }

    @Test func twoPaneSelectShowsInspectorAndChildTapSelectsChild() async throws {
        let fixture = try await makeGoalsFixture(size: CGSize(width: 1024, height: 768), posture: .unfolded(
            DisplayPosture.spreadLayout(contentBounds: CGRect(x: 0, y: 0, width: 1024, height: 768), division: nil)
        ))
        defer { fixture.host.close() }
        let year = try #require(fixture.session.catalog.first { $0.title == "Seed Year" })
        let quarter = try #require(fixture.session.catalog.first { $0.title == "Seed Quarter" })
        fixture.router.selectGoal(id: year.id)
        #expect(await fixture.waitUntilIdentifier("goals-inspector"))
        #expect(await fixture.waitUntilIdentifier("goals-inspector-title"))
        #expect(await fixture.waitUntilIdentifier("goals-child-row-\(quarter.id.uuidString)"))
        #expect(fixture.router.path(for: .goals) == [.goalInspector(year.id)])
        fixture.router.selectGoal(id: quarter.id)
        #expect(fixture.router.selectedGoalID == quarter.id)
        #expect(await fixture.waitUntilIdentifier("goals-inspector-title"))
    }

    @Test func onePanePushKeepsInspectorPathUntilPop() async throws {
        let fixture = try await makeGoalsFixture(size: CGSize(width: 390, height: 844), posture: .folded)
        defer { fixture.host.close() }
        let year = try #require(fixture.session.catalog.first { $0.title == "Seed Year" })
        fixture.router.selectGoal(id: year.id)
        #expect(await fixture.waitUntilIdentifier("goals-inspector"))
        #expect(fixture.router.path(for: .goals) == [.goalInspector(year.id)])
        fixture.router.setPath([], for: .goals)
        #expect(fixture.router.path(for: .goals).isEmpty)
        #expect(fixture.router.selectedGoalID == year.id)
        #expect(await fixture.waitUntilIdentifier("goals-pane-title"))
    }

    @Test func selectedRowKeepsTwelvePointSelectionBarGap() async throws {
        let fixture = try await makeGoalsFixture(size: CGSize(width: 1024, height: 768), posture: .unfolded(
            DisplayPosture.spreadLayout(contentBounds: CGRect(x: 0, y: 0, width: 1024, height: 768), division: nil)
        ))
        defer { fixture.host.close() }
        let life = try #require(fixture.session.catalog.first { $0.title == "Seed Life" })
        fixture.router.selectGoal(id: life.id)
        #expect(await fixture.waitUntilIdentifier("goals-status-\(life.id.uuidString)"))
        let row = try #require(fixture.measuredFrame("goals-tree-row-\(life.id.uuidString)"))
        let circle = try #require(fixture.measuredFrame("goals-status-\(life.id.uuidString)"))
        #expect(GoalsTreeRow.selectionBarGap == 12)
        #expect(circle.minX >= row.minX + 12 - 0.5)
        #expect(circle.width >= 44 - 0.01 && circle.height >= 44 - 0.01)
    }

    @Test func progressBarHidesWhenNarrowerThanThirtyTwoPoints() async throws {
        #expect(GoalProgressView.minimumBarWidth == 32)
        let wide = GoalsFrameBox()
        let wideHost = try HostedTodaySpread(size: CGSize(width: 120, height: 44)) {
            GoalProgressView(progress: 0.5, caption: "50%")
                .frame(width: 120)
                .onPreferenceChange(TodayFramePreferenceKey.self) { wide.values = $0 }
        }
        defer { wideHost.close() }
        #expect(await waitUntil { wide.values["goals-progress-bar"] != nil })
        let bar = try #require(wide.values["goals-progress-bar"])
        #expect(bar.width >= 32 - 0.5)

        let narrow = GoalsFrameBox()
        let narrowHost = try HostedTodaySpread(size: CGSize(width: 40, height: 44)) {
            GoalProgressView(progress: 0.5, caption: "50%")
                .frame(width: 40)
                .onPreferenceChange(TodayFramePreferenceKey.self) { narrow.values = $0 }
        }
        defer { narrowHost.close() }
        try await Task.sleep(for: .milliseconds(300))
        #expect(narrow.values["goals-progress-bar"] == nil)
    }

    @Test func nilSessionShowsGoalsLoadingState() async throws {
        let frames = GoalsFrameBox()
        let host = try HostedTodaySpread(size: CGSize(width: 390, height: 844)) {
            GoalsSessionPlaceholder()
                .onPreferenceChange(TodayFramePreferenceKey.self) { frames.values = $0 }
        }
        defer { host.close() }
        #expect(await waitUntil { frames.values["goals-session-loading"] != nil })
    }

    @Test func todayRowOpenSelectsGoalAndInspectorPath() async throws {
        let fixture = try await makeGoalsFixture(size: CGSize(width: 1024, height: 768), posture: .unfolded(
            DisplayPosture.spreadLayout(contentBounds: CGRect(x: 0, y: 0, width: 1024, height: 768), division: nil)
        ))
        defer { fixture.host.close() }
        let day = try #require(fixture.session.catalog.first { $0.title == "Seed Day Parent" })
        fixture.router.selectedTab = .today
        fixture.router.openGoal(id: day.id)
        #expect(fixture.router.selectedTab == .goals)
        #expect(fixture.router.selectedGoalID == day.id)
        #expect(fixture.router.path(for: .goals) == [.goalInspector(day.id)])
        #expect(await fixture.waitUntilIdentifier("goals-inspector-title"))
    }

    @Test func postureAndTabSwitchesKeepSelectionPathAndScrollAnchor() async throws {
        let fixture = try await makeGoalsFixture(size: CGSize(width: 1024, height: 768), posture: .unfolded(
            DisplayPosture.spreadLayout(contentBounds: CGRect(x: 0, y: 0, width: 1024, height: 768), division: nil)
        ))
        defer { fixture.host.close() }
        let year = try #require(fixture.session.catalog.first { $0.title == "Seed Year" })
        fixture.router.selectGoal(id: year.id)
        fixture.router.goalsTreeScrollAnchor = year.id.uuidString
        fixture.router.selectedTab = .today
        fixture.router.selectedTab = .goals
        #expect(fixture.router.selectedGoalID == year.id)
        #expect(fixture.router.path(for: .goals) == [.goalInspector(year.id)])
        #expect(fixture.router.goalsTreeScrollAnchor == year.id.uuidString)
        fixture.router.setPath([.goalInspector(year.id)], for: .goals)
        #expect(await fixture.waitUntilIdentifier("goals-inspector"))
    }

    @Test func landscapeTwoPaneKeepsTwentyPointCardInsetAtCappedType() async throws {
        let size = CGSize(width: 669, height: 444)
        let layout = DisplayPosture.spreadLayout(contentBounds: CGRect(origin: .zero, size: size), division: nil)
        let fixture = try await makeGoalsFixture(size: size, posture: .unfolded(layout), typeSize: .xxxLarge)
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("goals-tree-card"))
        let card = try #require(fixture.measuredFrame("goals-tree-card"))
        if layout.first.width < 320 {
            #expect(card.maxX <= layout.first.maxX - 20 + 1)
            #expect(card.minX >= layout.first.minX + 20 - 1)
        }
        let year = try #require(fixture.session.catalog.first { $0.title == "Seed Year" })
        fixture.router.selectGoal(id: year.id)
        #expect(await fixture.waitUntilIdentifier("goals-inspector"))
        let title = try #require(fixture.measuredFrame("goals-inspector-title"))
        #expect(title.maxX <= layout.second.maxX - 20 + 1)
    }

    @Test func narrowTwoPaneUsesEightPointIndentCappedAtTwentyFour() async throws {
        let size = CGSize(width: 444, height: 669)
        let layout = DisplayPosture.spreadLayout(contentBounds: CGRect(origin: .zero, size: size), division: nil)
        #expect(layout.first.width < 320)
        let fixture = try await makeGoalsFixture(size: size, posture: .unfolded(layout))
        defer { fixture.host.close() }
        let life = try #require(fixture.session.catalog.first { $0.title == "Seed Life" })
        let day = try #require(fixture.session.catalog.first { $0.title == "Seed Day" })
        #expect(await fixture.waitUntilIdentifier("goals-tree-row-\(day.id.uuidString)"))
        #expect(await fixture.waitUntilIdentifier("goals-pill-Month"))
        #expect(await fixture.waitUntilIdentifier("goals-tree-card"))
        let lifeRow = try #require(fixture.measuredFrame("goals-tree-row-\(life.id.uuidString)"))
        let dayRow = try #require(fixture.measuredFrame("goals-tree-row-\(day.id.uuidString)"))
        #expect(dayRow.minX >= lifeRow.minX + 24 - 1)
        #expect(dayRow.minX <= lifeRow.minX + 24 + 8)
        let monthPill = try #require(fixture.measuredFrame("goals-pill-Month"))
        #expect(monthPill.width > 44)
        let card = try #require(fixture.measuredFrame("goals-tree-card"))
        #expect(card.maxX <= layout.first.maxX - 20 + 1)
        #expect(card.minX >= layout.first.minX + 20 - 1)
    }

    @Test func narrowTwoPaneCardKeepsTrailingInsetAtCappedTypeSize() async throws {
        let size = CGSize(width: 444, height: 669)
        let layout = DisplayPosture.spreadLayout(contentBounds: CGRect(origin: .zero, size: size), division: nil)
        #expect(layout.first.width < 320)
        let fixture = try await makeGoalsFixture(size: size, posture: .unfolded(layout), typeSize: .xxxLarge)
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("goals-tree-card"))
        let card = try #require(fixture.measuredFrame("goals-tree-card"))
        #expect(card.maxX <= layout.first.maxX - 20 + 1)
        #expect(card.minX >= layout.first.minX + 20 - 1)
        let quarter = try #require(fixture.session.catalog.first { $0.title == "Seed Quarter" })
        let row = try #require(fixture.measuredFrame("goals-tree-row-\(quarter.id.uuidString)"))
        #expect(row.maxX <= card.maxX - 12 + 1)
        #expect(row.minX >= card.minX + 12 - 1)
    }

    @Test func pinsMeasurableConstantsQuickAddChildFieldAndStackedStatusPicker() async throws {
        #expect(GoalsTreeRow.narrowCardInset == 12)
        #expect(GoalInspectorView.statusSegmentHorizontalPadding == 8)

        let size = CGSize(width: 444, height: 669)
        let layout = DisplayPosture.spreadLayout(contentBounds: CGRect(origin: .zero, size: size), division: nil)
        let fixture = try await makeGoalsFixture(size: size, posture: .unfolded(layout), typeSize: .xxxLarge)
        defer { fixture.host.close() }
        #expect(await fixture.waitUntilIdentifier("goals-quick-add"))
        #expect(await fixture.waitUntilIdentifier("goals-quick-add-field"))
        #expect(await fixture.waitUntilIdentifier("goals-quick-add-button"))
        let quickAdd = try #require(fixture.measuredFrame("goals-quick-add"))
        let quickAddField = try #require(fixture.measuredFrame("goals-quick-add-field"))
        let quickAddButton = try #require(fixture.measuredFrame("goals-quick-add-button"))
        #expect(quickAddField.height >= 44 - 0.01)
        #expect(quickAddButton.width >= 44 - 0.01 && quickAddButton.height >= 44 - 0.01)
        #expect(quickAddButton.minY > quickAddField.maxY - 1)
        #expect(quickAdd.maxX <= layout.first.maxX - 20 + 1)

        let year = try #require(fixture.session.catalog.first { $0.title == "Seed Year" })
        fixture.router.selectGoal(id: year.id)
        #expect(await fixture.waitUntilIdentifier("goals-add-child-field"))
        #expect(await fixture.waitUntilIdentifier("goals-add-child-button"))
        let childField = try #require(fixture.measuredFrame("goals-add-child-field"))
        let childButton = try #require(fixture.measuredFrame("goals-add-child-button"))
        #expect(childField.height >= 44 - 0.01)
        #expect(childButton.width >= 44 - 0.01 && childButton.height >= 44 - 0.01)
        #expect(childButton.minY > childField.maxY - 1)
        #expect(await fixture.waitUntilIdentifier("goals-inspector-status-toDo"))
        #expect(await fixture.waitUntilIdentifier("goals-inspector-status-cancelled"))
        let toDo = try #require(fixture.measuredFrame("goals-inspector-status-toDo"))
        let cancelled = try #require(fixture.measuredFrame("goals-inspector-status-cancelled"))
        #expect(toDo.height >= 44 - 0.01)
        #expect(cancelled.height >= 44 - 0.01)
        #expect(cancelled.minY > toDo.maxY - 1)
        #expect(abs(toDo.width - cancelled.width) <= 1.5)

        let quarter = try #require(fixture.session.catalog.first { $0.title == "Seed Quarter" })
        #expect(await fixture.waitUntilIdentifier("goals-child-row-\(quarter.id.uuidString)"))
        #expect(await fixture.waitUntilIdentifier("goals-child-status-\(quarter.id.uuidString)"))
        let childRow = try #require(fixture.measuredFrame("goals-child-row-\(quarter.id.uuidString)"))
        let childCircle = try #require(fixture.measuredFrame("goals-child-status-\(quarter.id.uuidString)"))
        #expect(childCircle.minY >= childRow.minY + 20)
        #expect(childRow.height >= childCircle.height + 20)
    }

    @Test func wideInspectorChildRowsKeepCircleTitleAndRollupOnOneLine() async throws {
        let size = CGSize(width: 1024, height: 768)
        let layout = DisplayPosture.spreadLayout(contentBounds: CGRect(origin: .zero, size: size), division: nil)
        let fixture = try await makeGoalsFixture(size: size, posture: .unfolded(layout), typeSize: .large)
        defer { fixture.host.close() }
        let year = try #require(fixture.session.catalog.first { $0.title == "Seed Year" })
        let quarter = try #require(fixture.session.catalog.first { $0.title == "Seed Quarter" })
        fixture.router.selectGoal(id: year.id)
        #expect(await fixture.waitUntilIdentifier("goals-child-row-\(quarter.id.uuidString)"))
        #expect(await fixture.waitUntilIdentifier("goals-child-status-\(quarter.id.uuidString)"))
        let childRow = try #require(fixture.measuredFrame("goals-child-row-\(quarter.id.uuidString)"))
        let childCircle = try #require(fixture.measuredFrame("goals-child-status-\(quarter.id.uuidString)"))
        #expect(abs(childCircle.midY - childRow.midY) <= 8)
    }

    @Test func wideInspectorStatusSegmentsHaveEqualWidthAndSingleRow() async throws {
        let size = CGSize(width: 1024, height: 768)
        let layout = DisplayPosture.spreadLayout(contentBounds: CGRect(origin: .zero, size: size), division: nil)
        let fixture = try await makeGoalsFixture(size: size, posture: .unfolded(layout), typeSize: .large)
        defer { fixture.host.close() }
        let year = try #require(fixture.session.catalog.first { $0.title == "Seed Year" })
        fixture.router.selectGoal(id: year.id)
        let settled = await waitUntil(timeout: .seconds(5)) {
            guard let toDo = fixture.measuredFrame("goals-inspector-status-toDo"),
                  let cancelled = fixture.measuredFrame("goals-inspector-status-cancelled") else { return false }
            return toDo.width > 44 && abs(toDo.minY - cancelled.minY) <= 1
        }
        #expect(settled)
        let toDo = try #require(fixture.measuredFrame("goals-inspector-status-toDo"))
        let doing = try #require(fixture.measuredFrame("goals-inspector-status-doing"))
        let done = try #require(fixture.measuredFrame("goals-inspector-status-done"))
        let cancelled = try #require(fixture.measuredFrame("goals-inspector-status-cancelled"))
        #expect(abs(toDo.minY - cancelled.minY) <= 1)
        #expect(abs(toDo.width - doing.width) <= 1.5)
        #expect(abs(toDo.width - done.width) <= 1.5)
        #expect(cancelled.width >= toDo.width - 1.5)
        #expect(toDo.width >= 75)
    }

    @Test func handleCreatedGoalAppliesExplicitSelectionRule() throws {
        let day = try #require(PeriodKey(rawValue: "2026-04-15"))
        let router = PlannerRouter(activeSpread: day, selectedTab: .goals)
        let parent = Goal(title: "Parent", periodKey: day)
        let child = Goal(title: "Child", periodKey: day, parentID: parent.id)
        router.selectGoal(id: parent.id)

        GoalsAddField.handleCreatedGoal(child, in: router, selectInInspector: false)
        #expect(router.goalsTreeScrollAnchor == child.id.uuidString)
        #expect(router.selectedGoalID == parent.id)
        #expect(router.path(for: .goals) == [.goalInspector(parent.id)])

        GoalsAddField.handleCreatedGoal(child, in: router, selectInInspector: true)
        #expect(router.selectedGoalID == child.id)
        #expect(router.path(for: .goals) == [.goalInspector(child.id)])
    }

    @Test func twoPaneEditOpensEditorAndPinsFortyFourPointTargets() async throws {
        let size = CGSize(width: 1024, height: 768)
        let layout = DisplayPosture.spreadLayout(contentBounds: CGRect(origin: .zero, size: size), division: nil)
        let fixture = try await makeGoalsFixture(size: size, posture: .unfolded(layout), typeSize: .large)
        defer { fixture.host.close() }
        let year = try #require(fixture.session.catalog.first { $0.title == "Seed Year" })
        fixture.router.selectGoal(id: year.id)
        #expect(await fixture.waitUntilIdentifier("goals-inspector-edit"))
        let edit = try #require(fixture.measuredFrame("goals-inspector-edit"))
        #expect(edit.width >= 44 - 0.01 && edit.height >= 44 - 0.01)
        fixture.router.openGoalEditor(for: year, onePane: false)
        #expect(await fixture.waitUntilIdentifier("goals-editor"))
        #expect(await fixture.waitUntilIdentifier("goals-editor-save"))
        #expect(await fixture.waitUntilIdentifier("goals-editor-cancel"))
        #expect(await fixture.waitUntilIdentifier("goals-editor-level-year"))
        let save = try #require(fixture.measuredFrame("goals-editor-save"))
        let cancel = try #require(fixture.measuredFrame("goals-editor-cancel"))
        let yearPill = try #require(fixture.measuredFrame("goals-editor-level-year"))
        #expect(save.height >= 44 - 0.01 && cancel.height >= 44 - 0.01)
        #expect(yearPill.height >= 44 - 0.01)
        fixture.router.goalEditorDraft?.title = ""
        fixture.router.closeGoalEditor()
        #expect(await fixture.waitUntilIdentifier("goals-inspector"))
        #expect(fixture.session.goal(id: year.id)?.title == "Seed Year")
    }

    @Test func onePaneEditPushesEditorAndFoldKeepsDraft() async throws {
        let fixture = try await makeGoalsFixture(size: CGSize(width: 390, height: 844), posture: .folded)
        defer { fixture.host.close() }
        let year = try #require(fixture.session.catalog.first { $0.title == "Seed Year" })
        fixture.router.selectGoal(id: year.id)
        #expect(await fixture.waitUntilIdentifier("goals-inspector"))
        fixture.router.openGoalEditor(for: year, onePane: true)
        #expect(fixture.router.path(for: .goals) == [.goalInspector(year.id), .goalEditor(year.id)])
        #expect(await fixture.waitUntilIdentifier("goals-editor"))
        fixture.router.goalEditorDraft?.title = "Year Draft"
        #expect(fixture.router.goalEditorDraft?.title == "Year Draft")
        fixture.router.closeGoalEditor()
        #expect(fixture.router.path(for: .goals) == [.goalInspector(year.id)])
        #expect(await fixture.waitUntilIdentifier("goals-inspector"))
    }

    @Test func deletingGoalWhileEditorOpenShowsPlaceholder() async throws {
        let size = CGSize(width: 1024, height: 768)
        let layout = DisplayPosture.spreadLayout(contentBounds: CGRect(origin: .zero, size: size), division: nil)
        let fixture = try await makeGoalsFixture(size: size, posture: .unfolded(layout), typeSize: .large)
        defer { fixture.host.close() }
        let year = try #require(fixture.session.catalog.first { $0.title == "Seed Year" })
        fixture.router.selectGoal(id: year.id)
        fixture.router.openGoalEditor(for: year, onePane: false)
        #expect(await fixture.waitUntilIdentifier("goals-editor"))
        let repo = SwiftDataGoalRepository(context: fixture.container.mainContext)
        try await repo.delete(id: year.id)
        await fixture.session.load(period: PeriodKey.day(containing: Date(), timeZone: .current))
        #expect(fixture.session.goal(id: year.id) == nil)
        #expect(await fixture.waitUntilIdentifier("goals-select-placeholder"))
    }

    @Test func savingDayParentEditMovesSameDayChild() async throws {
        let day = PeriodKey.day(containing: Date(), timeZone: .current)
        let fixture = try await makeGoalsFixture(size: CGSize(width: 1024, height: 768), posture: .unfolded(
            DisplayPosture.spreadLayout(contentBounds: CGRect(x: 0, y: 0, width: 1024, height: 768), division: nil)
        ))
        defer { fixture.host.close() }
        let parent = try #require(fixture.session.catalog.first { $0.title == "Seed Day Parent" })
        let child = try #require(fixture.session.catalog.first { $0.title == "Seed Day Child" })
        let moved = PeriodKey.day(containing: Date().addingTimeInterval(86_400), timeZone: .current)
        let batch = GoalEditing.editedGoals(
            original: parent, title: parent.title, level: .day, period: moved, parentID: parent.parentID, in: fixture.session.catalog
        )
        #expect(batch.contains(where: { $0.id == child.id && $0.periodKey == moved }))
        #expect(await fixture.session.saveEditedGoals(batch, refreshPeriod: day))
        #expect(fixture.session.goal(id: parent.id)?.periodKey == moved)
        #expect(fixture.session.goal(id: child.id)?.periodKey == moved)
    }

    @Test func emptyTreeShowsSpecCopyWhileKeepingQuickAddAndPills() async throws {
        let day = PeriodKey.day(containing: Date(), timeZone: .current)
        let schema = Schema(versionedSchema: DuoPlannerSchemaV3.self)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, migrationPlan: DuoPlannerMigrationPlan.self, configurations: config)
        HostedTestStores.retain(container)
        let repo = SwiftDataGoalRepository(context: container.mainContext)
        let session = SpreadSession(repository: repo, calendar: StubCalendarEventProvider(status: .denied))
        await session.load(period: day)
        let frames = GoalsFrameBox()
        let router = PlannerRouter(activeSpread: day, selectedTab: .goals)
        let host = try HostedTodaySpread(size: CGSize(width: 390, height: 844)) {
            GoalsSpreadView(router: router, session: session, period: day)
                .environment(router)
                .environment(\.displayPosture, .folded)
                .onPreferenceChange(TodayFramePreferenceKey.self) { frames.values = $0 }
        }
        defer { host.close() }
        #expect(await waitUntil { frames.values["goals-empty"] != nil })
        #expect(frames.values["goals-quick-add-field"] != nil)
        #expect(frames.values["goals-pill-All"] != nil)
    }
}

@MainActor
private struct GoalsFixture {
    var host: HostedTodaySpread
    var session: SpreadSession
    var frames: GoalsFrameBox
    var container: ModelContainer
    var router: PlannerRouter

    func waitUntilIdentifier(_ identifier: String) async -> Bool {
        await waitUntil { self.frames.values[identifier] != nil }
    }

    func measuredFrame(_ identifier: String) -> CGRect? { frames.values[identifier] }
}

@MainActor
private final class GoalsFrameBox {
    var values: [String: CGRect] = [:]
}

@MainActor
private func makeGoalsFixture(size: CGSize, posture: DisplayPosture, typeSize: DynamicTypeSize? = nil) async throws -> GoalsFixture {
    let day = PeriodKey.day(containing: Date(), timeZone: .current)
    let ancestors = day.ancestorPeriodKeys()
    let yearKey = try #require(ancestors.first { $0.level == .year })
    let quarterKey = try #require(ancestors.first { $0.level == .quarter })
    let schema = Schema(versionedSchema: DuoPlannerSchemaV3.self)
    let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    let container = try ModelContainer(for: schema, migrationPlan: DuoPlannerMigrationPlan.self, configurations: config)
    HostedTestStores.retain(container)
    let repo = SwiftDataGoalRepository(context: container.mainContext)
    let life = Goal(title: "Seed Life", periodKey: .life, status: .doing)
    let year = Goal(title: "Seed Year", periodKey: yearKey, parentID: life.id)
    let quarter = Goal(title: "Seed Quarter", periodKey: quarterKey, parentID: year.id, status: .done)
    let skipped = Goal(title: "Seed Day", periodKey: day, parentID: quarter.id, status: .cancelled)
    let parent = Goal(title: "Seed Day Parent", periodKey: day, sortOrder: 1)
    let child = Goal(title: "Seed Day Child", periodKey: day, parentID: parent.id, status: .doing)
    for goal in [life, year, quarter, skipped, parent, child] { try await repo.save(goal) }
    let session = SpreadSession(repository: repo, calendar: StubCalendarEventProvider(status: .denied))
    await session.load(period: day)
    let frames = GoalsFrameBox()
    let router = PlannerRouter(activeSpread: day, selectedTab: .goals)
    let host = try HostedTodaySpread(size: size) {
        GoalsSpreadView(router: router, session: session, period: day)
            .environment(router)
            .environment(\.displayPosture, posture)
            .goalsFixtureTypeSize(typeSize)
            .onPreferenceChange(TodayFramePreferenceKey.self) { frames.values = $0 }
    }
    return GoalsFixture(host: host, session: session, frames: frames, container: container, router: router)
}

private extension View {
    @ViewBuilder func goalsFixtureTypeSize(_ typeSize: DynamicTypeSize?) -> some View {
        if let typeSize {
            environment(\.dynamicTypeSize, typeSize)
        } else {
            self
        }
    }
}
