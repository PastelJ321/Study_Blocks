import SwiftUI

struct EditorForm<Content: View>: View {
  @ViewBuilder var content: Content
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 22) { content }.padding(24).frame(
        maxWidth: .infinity, alignment: .leading)
    }.background(Color.card)
  }
}
struct EditorSection<Content: View>: View {
  let title: String
  @ViewBuilder var content: Content
  init(_ title: String, @ViewBuilder content: () -> Content) {
    self.title = title
    self.content = content()
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack {
        Text(title).font(StudyType.label).foregroundStyle(Color.studyAccent)
        Rectangle().fill(Color.cardBorder).frame(height: 1)
      }
      content
    }.frame(maxWidth: .infinity, alignment: .leading)
  }
}
struct EditorTextField: View {
  let title: String
  @Binding var text: String
  var axis: Axis = .horizontal
  init(_ title: String, text: Binding<String>, axis: Axis = .horizontal) {
    self.title = title
    _text = text
    self.axis = axis
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 7) {
      Text(title).font(StudyType.detail).foregroundStyle(Color.secondaryInk)
      TextField(title, text: $text, axis: axis).labelsHidden().textFieldStyle(.roundedBorder).font(
        StudyType.body)
    }
  }
}
struct EditorNumberField: View {
  let title: String
  @Binding var value: Int
  init(_ title: String, value: Binding<Int>, format: IntegerFormatStyle<Int>) {
    self.title = title
    _value = value
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 7) {
      Text(title).font(StudyType.detail).foregroundStyle(Color.secondaryInk)
      TextField(title, value: $value, format: .number).labelsHidden().textFieldStyle(.roundedBorder)
        .font(StudyType.body)
    }
  }
}
struct EditorOptionalNumberField: View {
  let title: String
  @Binding var value: Int?
  init(_ title: String, value: Binding<Int?>, format: IntegerFormatStyle<Int>) {
    self.title = title
    _value = value
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 7) {
      Text(title).font(StudyType.detail).foregroundStyle(Color.secondaryInk)
      TextField(title, value: $value, format: .number).labelsHidden().textFieldStyle(.roundedBorder)
        .font(StudyType.body)
    }
  }
}
