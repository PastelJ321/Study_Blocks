import AppKit
import SpriteKit

@MainActor enum JourneyMaterials {
  static func tile(water: Bool = false, night: SKTexture? = nil, feather: Bool = true) -> SKShader {
    SKShader(
      source: """
        void main() {
          vec2 uv=v_tex_coord;
          \(water ? "uv.x+=sin(uv.y*57.0+waterPhase*0.9)*0.0025*seaRoughness*step(uv.y,0.38);" : "")
          vec4 c=texture2D(u_texture,uv);
          float edge=mix(1.0,smoothstep(0.0,0.045,v_tex_coord.x)*smoothstep(0.0,0.045,1.0-v_tex_coord.x),featherEdges);
          vec3 lit=c.rgb*materialTint.rgb;
          \(night == nil ? "" : "lit=mix(lit,texture2D(nightTexture,uv).rgb,nightBlend);")
          float sky=smoothstep(0.57,0.88,uv.y)*smoothstep(0.25,0.65,c.b+c.g-c.r*0.6);
          vec3 dusk=mix(vec3(0.07,0.13,0.25),vec3(0.75,0.40,0.23),golden*0.8);
          lit=mix(lit,dusk,sky*skyNight*0.65);
          lit=mix(lit,mix(vec3(0.18,0.24,0.32),vec3(0.43,0.51,0.57),1.0-skyNight),sky*cloudCover*0.62);
          lit=mix(lit,mix(vec3(0.20,0.28,0.38),vec3(0.52,0.60,0.64),1.0-skyNight),atmosphereFog*smoothstep(0.1,0.8,uv.y)*0.58);
          if(auroraStrength>0.001) {
            float skyMask=smoothstep(0.62,0.80,uv.y)*smoothstep(0.0,0.12,c.b-max(c.r,c.g*0.94));
            float ribbon=exp(-pow((uv.y-0.84-0.055*sin(uv.x*8.0+effectTime*0.018))/0.037,2.0));
            lit+=vec3(0.10,0.54,0.39)*ribbon*skyMask*auroraStrength;
          }
          float nearMask=(1.0-smoothstep(0.3,0.65,uv.y));
          lit+=vec3(0.035,0.055,0.07)*wetness*nearMask*smoothstep(0.5,0.9,c.g+c.r);
          float frost=smoothstep(0.3,0.8,c.g+c.r*0.5)*snowCover;
          lit=mix(lit,vec3(0.80,0.87,0.91)*materialTint.rgb,frost);
          gl_FragColor=vec4(lit,c.a)*edge;
        }
        """,
      uniforms: [
        SKUniform(name: "materialTint", vectorFloat4: SIMD4<Float>(repeating: 1)),
        SKUniform(name: "featherEdges", float: feather ? 1 : 0),
        SKUniform(name: "atmosphereFog", float: 0), SKUniform(name: "skyNight", float: 0),
        SKUniform(name: "wetness", float: 0), SKUniform(name: "golden", float: 0),
        SKUniform(name: "snowCover", float: 0), SKUniform(name: "cloudCover", float: 0),
        SKUniform(name: "auroraStrength", float: 0), SKUniform(name: "effectTime", float: 0),
      ]
        + (water
          ? [SKUniform(name: "waterPhase", float: 0), SKUniform(name: "seaRoughness", float: 1)]
          : [])
        + (night.map {
          [SKUniform(name: "nightTexture", texture: $0), SKUniform(name: "nightBlend", float: 0)]
        } ?? []))
  }
  static func flat() -> SKShader {
    SKShader(
      source:
        "void main(){ vec4 c=texture2D(u_texture,v_tex_coord); gl_FragColor=c*materialTint; }",
      uniforms: [SKUniform(name: "materialTint", vectorFloat4: SIMD4<Float>(repeating: 1))])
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
  private static var shadowTexture: SKTexture?
  static func shadow() -> SKTexture {
    if let shadowTexture { return shadowTexture }
    let w = 256
    let h = 64
    let image = NSImage(size: NSSize(width: w, height: h))
    image.lockFocus()
    NSGradient(starting: JourneyArt.color(0x172B2A, alpha: 0.34), ending: .clear)!.draw(
      in: NSBezierPath(ovalIn: NSRect(x: 0, y: 0, width: w, height: h)),
      relativeCenterPosition: .zero)
    image.unlockFocus()
    let texture = SKTexture(image: image)
    shadowTexture = texture
    return texture
  }
  static func light(_ node: SKSpriteNode, _ light: JourneyLight, interior: Bool = false) {
    node.color = JourneyArt.color(
      light == .night ? 0x344D78 : light == .sunset ? 0xDCA475 : 0xFFF8E9)
    node.colorBlendFactor =
      light == .night ? (interior ? 0.42 : 0.50) : light == .sunset ? 0.20 : 0.025
  }
}
