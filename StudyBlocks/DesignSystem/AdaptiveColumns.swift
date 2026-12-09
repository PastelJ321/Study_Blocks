import SwiftUI

/// Reflows the same child views, preserving editor and control state across a resize.
struct AdaptiveColumns: Layout {
  var minimumPrimary: CGFloat = 500
  var secondary: CGFloat = 270
  var spacing: CGFloat = 24
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let width = proposal.width ?? 900
    guard subviews.count == 2 else { return .zero }
    let wide = width >= minimumPrimary + secondary + spacing
    let a = subviews[0].sizeThatFits(
      .init(width: wide ? width - secondary - spacing : width, height: nil))
    let b = subviews[1].sizeThatFits(.init(width: wide ? secondary : width, height: nil))
    return .init(
      width: width, height: wide ? max(a.height, b.height) : a.height + b.height + spacing)
  }
  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    guard subviews.count == 2 else { return }
    let wide = bounds.width >= minimumPrimary + secondary + spacing
    let firstWidth = wide ? bounds.width - secondary - spacing : bounds.width
    let first = subviews[0].sizeThatFits(.init(width: firstWidth, height: nil))
    subviews[0].place(
      at: bounds.origin, anchor: .topLeading,
      proposal: .init(width: firstWidth, height: first.height))
    subviews[1].place(
      at: .init(
        x: wide ? bounds.maxX - secondary : bounds.minX,
        y: wide ? bounds.minY : bounds.minY + first.height + spacing), anchor: .topLeading,
      proposal: .init(width: wide ? secondary : bounds.width, height: nil))
  }
}
