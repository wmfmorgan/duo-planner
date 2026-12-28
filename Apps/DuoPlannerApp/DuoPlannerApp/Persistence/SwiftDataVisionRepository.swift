import DuoPlannerCore
import Foundation
import SwiftData

enum VisionRecordMappingError: Error, Equatable, Sendable {
    case invalidRecord
}

private typealias V3VisionRecord = DuoPlannerSchemaV3.VisionEntryRecord

@MainActor
final class SwiftDataVisionRepository: VisionRepository {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func entry(for kind: VisionKind) async throws -> VisionEntry? {
        try latestRecord(for: kind).map { try mapped($0) }
    }

    func save(_ entry: VisionEntry) async throws {
        let kindRecords = try records(for: entry.kind)
        let existing = kindRecords.first
        let stored = existing ?? insertRecord()
        let keptID = stored.id
        stored.apply(entry)
        if existing != nil { stored.id = keptID }
        for record in kindRecords.dropFirst() {
            context.delete(record)
        }
        try context.save()
    }

    private func records() throws -> [V3VisionRecord] {
        try context.fetch(FetchDescriptor<V3VisionRecord>())
    }

    private func records(for kind: VisionKind) throws -> [V3VisionRecord] {
        try records().filter { $0.kindRaw == kind.rawValue }
            .sorted { $0.updatedAt > $1.updatedAt }
    }

    private func latestRecord(for kind: VisionKind) throws -> V3VisionRecord? {
        try records(for: kind).first
    }

    private func insertRecord() -> V3VisionRecord {
        let stored = V3VisionRecord()
        context.insert(stored)
        return stored
    }

    private func mapped(_ record: V3VisionRecord) throws -> VisionEntry {
        guard let entry = record.asVisionEntry() else { throw VisionRecordMappingError.invalidRecord }
        return entry
    }
}

extension DuoPlannerSchemaV3.VisionEntryRecord {
    func apply(_ entry: VisionEntry) {
        id = entry.id
        kindRaw = entry.kind.rawValue
        success = entry.success
        principles = entry.principles
        nonNegotiables = entry.nonNegotiables
        regretsToAvoid = entry.regretsToAvoid
        vision = entry.vision
        gaps = entry.gaps
        nextSteps = entry.nextSteps
        updatedAt = entry.updatedAt
    }

    func asVisionEntry() -> VisionEntry? {
        guard let kind = VisionKind(rawValue: kindRaw) else { return nil }
        return VisionEntry(
            id: id, kind: kind, success: success, principles: principles, nonNegotiables: nonNegotiables,
            regretsToAvoid: regretsToAvoid, vision: vision, gaps: gaps, nextSteps: nextSteps, updatedAt: updatedAt
        )
    }
}
