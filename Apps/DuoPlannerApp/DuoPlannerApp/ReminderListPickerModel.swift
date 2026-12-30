import Foundation
import Observation
import DuoPlannerCore

@MainActor
@Observable
final class ReminderListPickerModel {
    var pickerState: PickerState?
    var selected: Set<String> = []
    private var seededSelection = false
    private let session: SpreadSession
    private let period: PeriodKey

    init(session: SpreadSession, period: PeriodKey) {
        self.session = session
        self.period = period
    }

    func prepare() async {
        if !seededSelection {
            selected = Set(session.selectedReminderListIDs)
            seededSelection = true
        }
        switch await session.reminderAuthStatus() {
        case .notDetermined: pickerState = .connect
        case .denied: pickerState = .denied
        case .fullAccess:
            do {
                let lists = try await session.availableReminderLists()
                pickerState = lists.isEmpty ? .empty : .lists(lists)
            } catch { pickerState = .failed }
        }
    }

    func toggle(_ id: String) {
        if selected.contains(id) { selected.remove(id) } else { selected.insert(id) }
    }

    func connect() async {
        await session.connectReminders(period: period)
        await prepare()
    }

    func finish() async {
        // A second call rewrites the same selection and runs one extra reloadExternal, which is harmless.
        guard case .lists(let lists) = pickerState else { return }
        session.setSelectedReminderListIDs(lists.map(\.id).filter { selected.contains($0) })
        await session.reloadExternal(period: period)
    }
}
