import AppKit
import SpriteKit

@MainActor enum JourneyMaterials {
  static func tile(water: Bool = false) -> SKShader {
    SKShader(
      source: """
        void main() {
          vec2 uv=v_tex_coord;
          \(water ? "uv.x+=sin(uv.y*57.0+waterPhase*0.9)*0.0025*step(uv.y,0.38);" : "")
          vec4 c=texture2D(u_texture,uv);
          float edge=smoothstep(0.0,0.045,v_tex_coord.x)*smoothstep(0.0,0.045,1.0-v_tex_coord.x);
          gl_FragColor=c*materialTint*edge;
        }
        """,
      uniforms: [SKUniform(name: "materialTint", vectorFloat4: SIMD4<Float>(repeating: 1))]
        + (water ? [SKUniform(name: "waterPhase", float: 0)] : []))
  }
  static func aperture() -> SKShader {
    SKShader(
      source: """
        void main() {
          float a=1.0-smoothstep(0.90,0.995,texture2D(u_texture,v_tex_coord).a);
          gl_FragColor=vec4(a,a,a,a);
        }
        """)
  }
  static func water(reflection: Bool = false) -> SKShader {
    SKShader(
      source: """
        void main() {
          vec2 uv=v_tex_coord;
          uv.x+=sin(uv.y*57.0+phase*0.9)*0.0025;
          uv.y+=sin(uv.x*36.0+phase*0.55)*0.001;
          vec4 c=texture2D(u_texture,uv);
          gl_FragColor=c*materialTint*\(reflection ? "(0.18*(1.0-smoothstep(0.05,1.0,v_tex_coord.y)))" : "1.0");
        }
        """,
      uniforms: [
        SKUniform(name: "phase", float: 0),
        SKUniform(name: "materialTint", vectorFloat4: SIMD4<Float>(repeating: 1)),
      ])
  }
  static func shaderLight(_ shader: SKShader, _ light: JourneyLight, authored: Bool = false) {
    let hex: UInt32 =
      authored ? 0xFFFFFF : light == .night ? 0x596C96 : light == .sunset ? 0xF0C79F : 0xFFFFFF
    shader.uniformNamed("materialTint")?.vectorFloat4Value = SIMD4<Float>(
      Float(hex >> 16 & 255) / 255, Float(hex >> 8 & 255) / 255, Float(hex & 255) / 255, 1)
  }
  static func shadow() -> SKTexture {
    let w = 256
    let h = 64
    let image = NSImage(size: NSSize(width: w, height: h))
    image.lockFocus()
    NSGradient(starting: JourneyArt.color(0x172B2A, alpha: 0.34), ending: .clear)!.draw(
      in: NSBezierPath(ovalIn: NSRect(x: 0, y: 0, width: w, height: h)),
      relativeCenterPosition: .zero)
    image.unlockFocus()
    return SKTexture(image: image)
  }
  static func light(_ node: SKSpriteNode, _ light: JourneyLight, interior: Bool = false) {
    node.color = JourneyArt.color(
      light == .night ? 0x344D78 : light == .sunset ? 0xDCA475 : 0xFFF8E9)
    node.colorBlendFactor =
      light == .night ? (interior ? 0.42 : 0.50) : light == .sunset ? 0.20 : 0.025
  }
}
