import AppKit
import Combine
import Observation
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

@MainActor @Observable final class AppState {
  var store: StudyStore?
  var focus: FocusCoordinator?
  var startupError: String?
  var error: String?
  var notice: String?
  var page: Page = .today
  var selectedDay = StudyDate.key()
  var showNewBlock = false
  var showNewCourse = false
  var showSettings = false
  var undoAction: (() throws -> Void)?
  private var lastAutomaticRolloverDay: String?
  var undoLabel = "마지막 변경 취소"
  init() { openStore() }
  func openStore() {
    do {
      let args = ProcessInfo.processInfo.arguments
      let url = args.firstIndex(of: "--store-path").flatMap {
        args.indices.contains($0 + 1) ? URL(fileURLWithPath: args[$0 + 1]) : nil
      }
      store = try StudyStore(container: StudyStore.makeContainer(url: url))
      focus = FocusCoordinator(store: store!)
      startupError = nil
    } catch { startupError = error.localizedDescription }
  }
  func perform(_ action: () throws -> Void) {
    do { try action() } catch { self.error = "변경을 저장하지 못했습니다.\n\(error.localizedDescription)" }
  }
  func toggle(_ block: StudyBlock) {
    guard let store else { return }
    let id = block.id
    let old = store.status(block)
    perform {
      try store.setStatus(block, old == .done ? .pending : .done)
      undoAction = {
        if let b = store.blocks.first(where: { $0.id == id }) { try store.setStatus(b, old) }
      }
      undoLabel = "학습 상태 변경 취소"
    }
  }
  func move(_ block: StudyBlock, to day: String) {
    guard let store else { return }
    let id = block.id
    let old = block.day
    let oldOrder = block.order
    perform {
      try store.move(block, to: day)
      undoAction = {
        if let b = store.blocks.first(where: { $0.id == id }) {
          try store.move(b, to: old, order: oldOrder)
        }
      }
      undoLabel = "날짜 변경 취소"
    }
  }
  func cancelPlan(_ block: StudyBlock) {
    guard let store else { return }
    perform {
      try store.cancelPlan(block)
      undoAction = { try store.restorePlan(block) }
      undoLabel = "계획 취소 되돌리기"
      notice = "계획을 취소했습니다."
    }
  }
  func restorePlan(_ block: StudyBlock) {
    guard let store else { return }
    perform {
      try store.restorePlan(block)
      undoAction = { try store.cancelPlan(block, allowCompleted: true) }
      undoLabel = "계획 복원 되돌리기"
      notice = "원래 날짜에 계획을 복원했습니다."
    }
  }
  func undo() {
    if let action = undoAction {
      perform {
        try action()
        undoAction = nil
        notice = "변경을 되돌렸습니다."
      }
    }
  }
  func prepareDay(_ day: String) {
    perform {
      try store?.materialize(day: day)
      if UserDefaults.standard.bool(forKey: "automaticRollover"), day == StudyDate.key(),
        lastAutomaticRolloverDay != day
      {
        _ = try store?.rollover(to: day)
        lastAutomaticRolloverDay = day
      }
    }
  }
  func exportBackup() {
    guard let store else { return }
    let panel = NSSavePanel()
    panel.allowedContentTypes = [.json]
    panel.nameFieldStringValue = "공부블록-\(StudyDate.key()).json"
    guard panel.runModal() == .OK, let url = panel.url else { return }
    if let focus, focus.session != nil {
      focus.error = nil
      focus.tick()
      focus.save()
      guard focus.error == nil else {
        error = focus.error
        return
      }
    }
    perform {
      try store.exportJSON().write(to: url, options: .atomic)
      notice = "백업을 저장했습니다."
    }
  }
  func importBackup() {
    guard let store else { return }
    guard focus?.session == nil else {
      error = "여행을 종료한 뒤 백업을 가져와 주세요."
      return
    }
    let panel = NSOpenPanel()
    panel.allowedContentTypes = [.json]
    panel.allowsMultipleSelection = false
    guard panel.runModal() == .OK, let url = panel.url else { return }
    perform {
      let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
      guard size <= 20_000_000 else { throw StudyError.invalid("백업 파일은 20MB 이하만 가져올 수 있습니다.") }
      let data = try Data(contentsOf: url)
      let b = try StudyStore.inspectBackup(data)
      let alert = NSAlert()
      alert.messageText = "백업으로 복원할까요?"
      alert.informativeText =
        "현재 데이터를 강좌 \(b.courses.count)개, 학습 블록 \(b.blocks.count)개(취소 \(b.cancellations?.count ?? 0)개), 여행 기록 \(b.focusSessions?.count ?? 0)개로 교체합니다. 현재 데이터는 복원 전 백업으로 보관합니다."
      alert.addButton(withTitle: "복원")
      alert.addButton(withTitle: "취소")
      guard alert.runModal() == .alertFirstButtonReturn else { return }
      let folder = URL.applicationSupportDirectory.appendingPathComponent(StudyStore.bundleID)
        .appendingPathComponent("Backups")
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      let backup = folder.appendingPathComponent("before-restore-\(UUID().uuidString).json")
      try store.exportJSON().write(to: backup, options: .atomic)
      try store.restoreJSON(data)
      focus?.reload()
      undoAction = nil
      notice = "백업을 복원했습니다."
    }
  }
}
