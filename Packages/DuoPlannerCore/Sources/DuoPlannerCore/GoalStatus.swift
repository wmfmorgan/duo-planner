import Foundation

public enum GoalStatus: String, CaseIterable, Sendable, Codable {
    case toDo, doing, done, cancelled

    public static var active: Self { .toDo }
    public static var completed: Self { .done }
    public static var archived: Self { .cancelled }

    public init?(rawValue: String) {
        switch rawValue {
        case "toDo", "active": self = .toDo
        case "doing": self = .doing
        case "done", "completed": self = .done
        case "cancelled", "archived": self = .cancelled
        default: return nil
        }
    }

    public var primaryToggle: GoalStatus {
        self == .done || self == .cancelled ? .toDo : .done
    }
}
