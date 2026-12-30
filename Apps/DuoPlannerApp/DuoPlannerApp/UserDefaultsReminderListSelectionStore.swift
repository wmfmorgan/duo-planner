import DuoPlannerCore
import Foundation

final class UserDefaultsReminderListSelectionStore: ReminderListSelectionStore {
    static let key = "reminders.selectedListIDs"

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var selectedIDs: [String] {
        defaults.stringArray(forKey: Self.key) ?? []
    }

    func setSelectedIDs(_ selectedIDs: [String]) {
        defaults.set(selectedIDs, forKey: Self.key)
    }
}
