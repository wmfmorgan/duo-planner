import Testing
@testable import DuoPlannerCore

@Test func goalStatusMapsLegacyRawValuesAndWritesV2() {
    #expect(GoalStatus(rawValue: "active") == .toDo)
    #expect(GoalStatus(rawValue: "completed") == .done)
    #expect(GoalStatus(rawValue: "archived") == .cancelled)
    #expect(GoalStatus(rawValue: "toDo") == .toDo)
    #expect(GoalStatus(rawValue: "doing") == .doing)
    #expect(GoalStatus(rawValue: "done") == .done)
    #expect(GoalStatus(rawValue: "cancelled") == .cancelled)
    #expect(GoalStatus(rawValue: "nope") == nil)
    #expect(GoalStatus.active == .toDo)
    #expect(GoalStatus.completed == .done)
    #expect(GoalStatus.archived == .cancelled)
    #expect(GoalStatus.toDo.rawValue == "toDo")
    #expect(GoalStatus.done.rawValue == "done")
    #expect(GoalStatus.cancelled.rawValue == "cancelled")
    #expect(GoalStatus.allCases == [.toDo, .doing, .done, .cancelled])
}

@Test func goalStatusPrimaryToggleReopensOrCompletes() {
    #expect(GoalStatus.toDo.primaryToggle == .done)
    #expect(GoalStatus.doing.primaryToggle == .done)
    #expect(GoalStatus.done.primaryToggle == .toDo)
    #expect(GoalStatus.cancelled.primaryToggle == .toDo)
}

@Test func lifeDomainHasEightFixedCases() {
    #expect(LifeDomain.allCases.map(\.rawValue) == [
        "marital", "social", "career", "family", "health", "recreation", "spiritual", "financial",
    ])
}
