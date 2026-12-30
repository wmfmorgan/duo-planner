import Foundation

public protocol ReminderProvider: Sendable {
    var authStatus: ReminderAuthStatus { get async }
    func requestAccess() async -> ReminderAuthStatus
    func reminders(listIDs: [String], on day: PeriodKey) async throws -> [ReminderItem]
    func setCompleted(id: String, _ completed: Bool) async throws
    func lists() async throws -> [ReminderList]
}

public protocol ReminderListSelectionStore: AnyObject {
    var selectedIDs: [String] { get }
    func setSelectedIDs(_ selectedIDs: [String])
}

public enum ReminderSourceError: Error, Sendable {
    case unavailable
}

public struct ReminderSource {
    public var provider: any ReminderProvider
    public var lists: any ReminderListSelectionStore

    public init(provider: any ReminderProvider, lists: any ReminderListSelectionStore) {
        self.provider = provider
        self.lists = lists
    }
}

public struct ReminderListSelection: Equatable, Sendable {
    public var selectedIDs: [String]
    public var needsListChoice: Bool

    public init(selectedIDs: [String], needsListChoice: Bool) {
        self.selectedIDs = selectedIDs
        self.needsListChoice = needsListChoice
    }
}

public func reconcileReminderListSelection(
    store: any ReminderListSelectionStore,
    available: [ReminderList]
) -> ReminderListSelection {
    if available.isEmpty {
        return ReminderListSelection(
            selectedIDs: store.selectedIDs,
            needsListChoice: store.selectedIDs.isEmpty
        )
    }
    let availableIDs = Set(available.map(\.id))
    let kept = store.selectedIDs.filter { availableIDs.contains($0) }
    if kept != store.selectedIDs {
        store.setSelectedIDs(kept)
    }
    return ReminderListSelection(selectedIDs: kept, needsListChoice: kept.isEmpty)
}
