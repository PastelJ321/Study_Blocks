import SpriteKit

/// A painted, top-down railway texture projected onto a 2D trapezoid; no mesh or 3D camera.
@MainActor final class ForwardTrackLayer {
  let root = SKNode()
  let surface: SKSpriteNode
  init(light: JourneyLight, height: CGFloat = 510) {
    surface = SKSpriteNode(texture: JourneyArt.texture("ArtForwardBallast"))
    surface.size = CGSize(width: 1600, height: height)
    surface.anchorPoint = CGPoint(x: 0.5, y: 0)
    surface.position = CGPoint(x: 800, y: 0)
    surface.shader = SKShader(
      source: """
        void main() {
          vec2 uv=v_tex_coord;
          float spread=mix(0.75,0.025,uv.y);
          uv.x=(uv.x-0.5)/spread+0.5;
          float longitudinal=uv.y/max(0.03,1.0-uv.y)*0.8;
          uv.y=fract(longitudinal-travel);
          vec4 c=texture2D(u_texture,uv);
          float edge=smoothstep(0.0,0.12,uv.x)*smoothstep(0.0,0.12,1.0-uv.x);
          gl_FragColor=c*materialTint*edge*(1.0-smoothstep(0.82,1.0,v_tex_coord.y));
        }
        """,
      uniforms: [
        SKUniform(name: "travel", float: 0),
        SKUniform(name: "materialTint", vectorFloat4: SIMD4<Float>(repeating: 1)),
      ])
    JourneyMaterials.shaderLight(surface.shader!, light)
    root.addChild(surface)
    root.zPosition = 2
  }
  func render(time: Double, distance: Double) {
    surface.shader?.uniformNamed("travel")?.floatValue = Float(distance * 2.5)
  }
}
