// The end of a guided minute sends a paper lantern from the near shore out onto the lake.
#if os(visionOS)
import RealityKit
import UIKit

@MainActor
final class StillwaterLanterns {
    let root = Entity()
    private let lantern: Entity
    private let newLight = Entity()
    private var releaseTime: Float?
    private var releasedMinute = 0

    init() {
        lantern = Self.makeLantern()
        for index in 0..<2 {
            let light = lantern.clone(recursive: true)
            root.addChild(light)
            light.position = index == 0 ? [-2.55, 0.10, -8.15] : [2.95, 0.10, -12.6]
            light.orientation = simd_quatf(angle: index == 0 ? 0.37 : -0.68, axis: [0, 1, 0])
        }
        newLight.addChild(lantern)
        newLight.isEnabled = false
        root.addChild(newLight)
    }

    func release(minute: Int, time: Float, moving: Bool) {
        guard minute > releasedMinute else { return }
        releasedMinute = minute
        releaseTime = time
        newLight.isEnabled = true
        update(time: time, moving: moving)
    }

    func update(time: Float, moving: Bool) {
        guard let releaseTime else { return }
        let age = time - releaseTime
        let progress: Float = moving ? min(age / 50, 1) : 0.35
        let sway = moving ? sin(age * 0.59) : 0
        newLight.position = [2.02 + 1.67 * progress + 0.22 * sin(.pi * progress),
                             0.108 + 0.005 * sway, -2.82 - 5.7 * progress]
        newLight.orientation = simd_quatf(angle: 0.32 + 0.72 * progress, axis: [0, 1, 0])
            * simd_quatf(angle: 0.018 * sway, axis: [0, 0, 1])
        let scale: Float = moving ? min(1, 0.18 + age * 0.75) : 1
        newLight.scale = .init(repeating: scale)
    }

    private static func makeLantern() -> Entity {
        let model = Entity()
        let wood = GardenSculpture.material(0x8F6849, roughness: 0.58)
        let frame = GardenSculpture.material(0xA27E57, roughness: 0.68)
        let base = ModelEntity(mesh: .generateBox(size: [0.275, 0.032, 0.275], cornerRadius: 0.012),
                               materials: [wood])
        base.position.y = 0.021
        model.addChild(base)

        var paper = PhysicallyBasedMaterial()
        paper.baseColor = .init(tint: UIColor(red: 1, green: 0.83, blue: 0.58, alpha: 1))
        let texture = paperTexture().map { MaterialParameters.Texture($0) }
        paper.emissiveColor = .init(color: UIColor(red: 1, green: 0.84, blue: 0.66, alpha: 1), texture: texture)
        paper.emissiveIntensity = 1.3
        paper.roughness = 0.95
        let shade = ModelEntity(mesh: .generateBox(size: [0.196, 0.235, 0.196], cornerRadius: 0.006),
                                materials: [paper])
        shade.position.y = 0.156
        model.addChild(shade)
        let spar = MeshResource.generateBox(size: [0.006, 0.243, 0.006])
        for x: Float in [-0.098, 0.098] {
            for z: Float in [-0.098, 0.098] {
                let strut = ModelEntity(mesh: spar, materials: [frame])
                strut.position = [x, 0.156, z]
                model.addChild(strut)
            }
        }
        let cap = ModelEntity(mesh: .generateBox(size: [0.211, 0.011, 0.211], cornerRadius: 0.002), materials: [frame])
        cap.position.y = 0.275
        model.addChild(cap)
        // Broken slivers of warm light beneath each floating lamp read even in the distant water.
        var glint = UnlitMaterial(color: UIColor(red: 1, green: 0.75, blue: 0.40, alpha: 1))
        glint.blending = .transparent(opacity: .init(floatLiteral: 0.26))
        for index in 0..<8 {
            let i = Float(index)
            let strip = ModelEntity(mesh: .generatePlane(width: 0.21 - i * 0.017, depth: 0.014, cornerRadius: 0.007),
                                    materials: [glint])
            strip.position = [0.015 * sin(i * 2), 0.016, 0.15 + i * 0.035]
            model.addChild(strip)
        }
        return model
    }

    private static func paperTexture() -> TextureResource? {
        let side = 128
        var state: UInt32 = 21
        var rgba = [UInt8]()
        for y in 0..<side {
            for x in 0..<side {
                state = state &* 1_664_525 &+ 1_013_904_223
                let grain = Float(state >> 24) / 255
                let u = Float(x) / Float(side) - 0.5
                let v = Float(y) / Float(side) - 0.63
                let glow = exp(-9 * u * u - 4 * v * v)
                rgba += [UInt8(202 + 47 * glow + 6 * grain), UInt8(120 + 90 * glow + 8 * grain),
                         UInt8(56 + 72 * glow + 6 * grain), 255]
            }
        }
        guard let data = CGDataProvider(data: Data(rgba) as CFData),
              let image = CGImage(width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32,
                                  bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: .init(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                                  provider: data, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else { return nil }
        return try? TextureResource.generate(from: image, options: .init(semantic: .color))
    }
}
#endif
