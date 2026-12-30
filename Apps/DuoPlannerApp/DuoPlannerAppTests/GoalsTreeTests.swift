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
}

@MainActor
private struct GoalsFixture {
    var host: HostedTodaySpread
    var session: SpreadSession
    var frames: GoalsFrameBox
    var container: ModelContainer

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
    return GoalsFixture(host: host, session: session, frames: frames, container: container)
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
