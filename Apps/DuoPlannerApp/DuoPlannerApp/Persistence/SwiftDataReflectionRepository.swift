import DuoPlannerCore
import Foundation
import SwiftData

enum ReflectionRecordMappingError: Error, Equatable, Sendable {
    case invalidRecord
    case duplicateID
}

private typealias V3ReflectionRecord = DuoPlannerSchemaV3.ReflectionRecord

@MainActor
final class SwiftDataReflectionRepository: ReflectionRepository {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func append(_ reflection: Reflection) async throws {
        if try record(id: reflection.id) != nil { throw ReflectionRecordMappingError.duplicateID }
        let stored = V3ReflectionRecord()
        stored.apply(reflection)
        context.insert(stored)
        try context.save()
    }

    func reflections(level: TimeframeLevel?, periodKey: PeriodKey?) async throws -> [Reflection] {
        try records().map { try mapped($0) }
            .filter { reflection in
                if let level, reflection.level != level { return false }
                if let periodKey, reflection.periodKey != periodKey { return false }
                return true
            }
            .sorted { $0.createdAt > $1.createdAt }
    }

    private func records() throws -> [V3ReflectionRecord] {
        try context.fetch(FetchDescriptor<V3ReflectionRecord>())
    }

    private func record(id: UUID) throws -> V3ReflectionRecord? {
        try records().first { $0.id == id }
    }

    private func mapped(_ record: V3ReflectionRecord) throws -> Reflection {
        guard let reflection = record.asReflection() else {
            throw ReflectionRecordMappingError.invalidRecord
        }
        return reflection
    }
}

extension DuoPlannerSchemaV3.ReflectionRecord {
    func apply(_ reflection: Reflection) {
        id = reflection.id
        levelRaw = reflection.level.rawValue
        periodKey = reflection.periodKey.rawValue
        wins = reflection.wins
        improvements = reflection.improvements
        createdAt = reflection.createdAt
    }

    func asReflection() -> Reflection? {
        guard let level = TimeframeLevel(rawValue: levelRaw),
              let key = PeriodKey(level: level, rawValue: periodKey),
              [.day, .week, .month, .quarter].contains(level)
        else { return nil }
        return Reflection(
            id: id, level: level, periodKey: key, wins: wins, improvements: improvements, createdAt: createdAt
        )
    }
}
