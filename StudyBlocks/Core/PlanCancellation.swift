import Foundation
import SwiftData

@Model public final class PlanCancellation {
  @Attribute(.unique) public var id: UUID
  public var cancelledAt: Date
  public init(id: UUID, cancelledAt: Date = Date()) {
    self.id = id
    self.cancelledAt = cancelledAt
  }
}
public struct PlanCancellationRecord: Codable {
  public var id: UUID
  public var cancelledAt: Date
  public init(_ model: PlanCancellation) {
    id = model.id
    cancelledAt = model.cancelledAt
  }
}
// Additive tables keep every V1–V3 persistent model unchanged.
@Model public final class JourneyWorldRecord {
  @Attribute(.unique) public var id: String
  public var payload: Data
  public init(payload: Data) {
    id = "world"
    self.payload = payload
  }
}
@Model public final class JourneyTravelRecord {
  @Attribute(.unique) public var id: UUID
  public var payload: Data
  public init(id: UUID, payload: Data) {
    self.id = id
    self.payload = payload
  }
}
public enum StudySchemaV4: VersionedSchema {
  public static var versionIdentifier: Schema.Version { .init(4, 0, 0) }
  public static var models: [any PersistentModel.Type] {
    StudySchemaV3.models + [
      PlanCancellation.self, JourneyWorldRecord.self, JourneyTravelRecord.self,
    ]
  }
}
extension StudyStore {
  public func isCancelled(_ block: StudyBlock) -> Bool {
    cancellations.contains { $0.id == block.id }
  }
  public func isScheduled(_ block: StudyBlock) -> Bool { !block.archived && !isCancelled(block) }
  public func cancelPlan(_ block: StudyBlock, allowCompleted: Bool = false) throws {
    guard !isCancelled(block) else { return }
    guard allowCompleted || status(block) != .done else {
      throw StudyError.invalid("완료한 학습은 계획 취소 대신 완료 취소를 사용해 주세요.")
    }
    try transaction {
      context.insert(PlanCancellation(id: block.id))
      context.insert(
        StudyEvent(
          action: "계획 취소", title: block.title, blockID: block.id, courseID: block.courseID,
          lesson: block.lesson, fromDay: block.day))
    }
  }
  public func restorePlan(_ block: StudyBlock) throws {
    guard let cancelled = cancellations.first(where: { $0.id == block.id }) else { return }
    if block.kind == .lecture,
      blocks.contains(where: {
        $0.id != block.id && isScheduled($0) && $0.courseID == block.courseID
          && $0.lesson == block.lesson && $0.kind == .lecture
      })
    {
      throw StudyError.invalid("같은 강의가 다른 계획에 있습니다. 기존 계획의 날짜를 변경해 주세요.")
    }
    if block.kind == .lecture, let course = course(block.courseID), let lesson = block.lesson,
      lesson > course.total
    {
      throw StudyError.invalid("강좌의 전체 강의 수를 확인한 뒤 계획을 복원해 주세요.")
    }
    let oldArchived = block.archived
    do {
      try transaction {
        block.archived = false
        context.delete(cancelled)
        context.insert(
          StudyEvent(
            action: "계획 복원", title: block.title, blockID: block.id, courseID: block.courseID,
            lesson: block.lesson, toDay: block.day))
      }
    } catch {
      block.archived = oldArchived
      throw error
    }
  }
}
