import AppKit
import SwiftUI

enum StudyType {
  static let page = Font.system(size: 28, weight: .semibold)
  static let section = Font.system(size: 18, weight: .semibold)
  static let title = Font.system(size: 17, weight: .semibold)
  static let body = Font.system(size: 14)
  static let label = Font.system(size: 14, weight: .medium)
  static let detail = Font.system(size: 13)
  static let small = Font.system(size: 12, weight: .medium)
  static let quantity = Font.system(size: 32, weight: .medium, design: .rounded).monospacedDigit()
  static let index = Font.system(size: 24, weight: .medium, design: .rounded).monospacedDigit()
}
enum StudySpace {
  static let tight: CGFloat = 4, small: CGFloat = 8, regular: CGFloat = 12
  static let section: CGFloat = 20, page: CGFloat = 28, gutter: CGFloat = 24
}
enum IndexTokens {
  static let cardRadius: CGFloat = 6, compactRadius: CGFloat = 4, tagRadius: CGFloat = 3
  static let pageMaxWidth: CGFloat = 1500
}
extension Color {
  static func ink(_ light: UInt32, _ dark: UInt32, alpha: CGFloat = 1) -> Color {
    Color(
      nsColor: NSColor(name: nil) { appearance in
        let hex = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
        return NSColor(
          calibratedRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
          blue: CGFloat(hex & 255) / 255, alpha: alpha)
      })
  }
  static let studyAccent = ink(0x236455, 0x89C4AD)
  static let canvas = ink(0xF3F2ED, 0x151A1D)
  static let card = ink(0xFFFDF8, 0x21282D)
  static let cardMuted = ink(0xEAECE6, 0x1A2226)
  static let surfaceSubtle = ink(0xE8E9E2, 0x2B3438)
  static let graphite = ink(0x25312F, 0xE9EEE6)
  static let secondaryInk = ink(0x64706A, 0xAFBBB4)
  static let cardBorder = ink(0xD9DED3, 0x3A464B)
  static let cardBorderStrong = ink(0xA9B9AD, 0x657B7E)
  static let sidebar = ink(0xE9EDE4, 0x182125)
  static func subject(_ subject: String) -> Color {
    switch subject {
    case "수학": ink(0x315F9C, 0x97BEF2)
    case "국어": ink(0x9D4D3D, 0xEDA78F)
    case "영어": ink(0x76529B, 0xC5A8E4)
    case "과학": ink(0x26715F, 0x89CBB0)
    case "사회": ink(0x91641E, 0xE1BF7F)
    case "한국사": ink(0x875640, 0xDBAD8D)
    default: ink(0x566C73, 0xABBDC0)
    }
  }
  static func subjectPaper(_ subject: String) -> Color {
    switch subject {
    case "수학": ink(0xEDF2FA, 0x243241)
    case "국어": ink(0xF8EEE7, 0x3A2C2A)
    case "영어": ink(0xF2EDF7, 0x312B3E)
    case "과학": ink(0xEAF3E9, 0x23372F)
    case "사회": ink(0xF7F0DF, 0x393225)
    case "한국사": ink(0xF4EDE4, 0x372F2A)
    default: ink(0xEAF0EF, 0x293438)
    }
  }
}
struct StudyButtonStyle: ButtonStyle {
  var primary = false
  @Environment(\.isEnabled) private var enabled
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.font(StudyType.label)
      .padding(.horizontal, 14).padding(.vertical, 9)
      .foregroundStyle(primary ? Color.card : Color.graphite)
      .background(primary ? Color.studyAccent : Color.card, in: RoundedRectangle(cornerRadius: 5))
      .overlay(RoundedRectangle(cornerRadius: 5).stroke(primary ? .clear : Color.cardBorder))
      .opacity(!enabled ? 0.45 : configuration.isPressed ? 0.75 : 1)
      .contentShape(RoundedRectangle(cornerRadius: 5))
  }
}
struct StudyPanel<Content: View>: View {
  var title: String
  @ViewBuilder var content: Content
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text(title).font(StudyType.section)
      content
    }.padding(20).frame(maxWidth: .infinity, alignment: .leading)
      .background(Color.card, in: RoundedRectangle(cornerRadius: IndexTokens.cardRadius))
      .overlay(RoundedRectangle(cornerRadius: IndexTokens.cardRadius).stroke(Color.cardBorder))
  }
}
