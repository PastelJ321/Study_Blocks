import SpriteKit

/// Only the painted scenery layer changes. Room geometry, vehicle anchors and animation phase survive.
@MainActor final class SceneryTransitionController {
  private var retiring: [SKSpriteNode] = []
  func replace(_ node: SKSpriteNode, texture: SKTexture, shader: SKShader?, animated: Bool) {
    clear()
    if animated, let parent = node.parent {
      let previous = SKSpriteNode(texture: node.texture)
      previous.size = node.size
      previous.anchorPoint = node.anchorPoint
      previous.position = node.position
      previous.shader = node.shader
      previous.zPosition = node.zPosition + 0.01
      parent.addChild(previous)
      retiring.append(previous)
      previous.run(
        .sequence([
          .fadeOut(withDuration: 1.2), .removeFromParent(),
          .run { [weak self] in self?.retiring.removeAll() },
        ]))
    }
    node.texture = texture
    node.shader = shader
  }
  func clear() {
    for n in retiring {
      n.removeAllActions()
      n.removeFromParent()
    }
    retiring.removeAll()
  }
}
