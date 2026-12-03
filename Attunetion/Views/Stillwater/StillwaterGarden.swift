#if os(visionOS)
import RealityKit
import SwiftUI
import UIKit

/// The controls share the garden's world coordinates, so they stay in place when a person looks around.
struct StillwaterGarden<Controls: View>: View {
    let breath: Double
    let isStill: Bool
    let completedMinutes: Int
    let controlsCollapsed: Bool
    @ViewBuilder let controls: () -> Controls
    @State private var lakeActivation: EventSubscription?

    init(breath: Double, isStill: Bool, completedMinutes: Int = 0, controlsCollapsed: Bool = false, @ViewBuilder controls: @escaping () -> Controls) {
        self.breath = breath
        self.isStill = isStill
        self.completedMinutes = completedMinutes
        self.controlsCollapsed = controlsCollapsed
        self.controls = controls
    }

    var body: some View {
        RealityView { content, attachments in
            let sculpture = GardenSculpture.make()
            sculpture.position = GardenSculpture.position
            content.add(sculpture)
            GardenSculpture.setBreath(in: sculpture, amount: breath, isStill: isStill)

            let world = await StillwaterWorld.make()
            StillwaterWorld.setMotion(in: world, enabled: !isStill)
            content.add(world)
            if let water = world.children.first(where: { $0.components.has(StillwaterSurface.self) }) {
                var accessibility = AccessibilityComponent()
                accessibility.isAccessibilityElement = true
                accessibility.label = LocalizedStringResource("Ripple the water", table: "Stillwater")
                accessibility.traits = .button
                accessibility.systemActions = .activate
                water.components.set(accessibility)
                lakeActivation = content.subscribe(to: AccessibilityEvents.Activate.self, on: water) { event in
                    StillwaterWorld.touch(event.entity, at: [1.45, 0, -2.65])
                }
            }
            // Present gaze targets once the world and its input surfaces are in place.
            if let panel = attachments.entity(for: "session") {
                panel.position = [0, 1.45, -1.65]
                content.add(panel)
            }
        } update: { content, attachments in
            attachments.entity(for: "session")?.position.y = controlsCollapsed ? 1.10 : 1.45
            for entity in content.entities {
                switch entity.name {
                case GardenSculpture.name:
                    GardenSculpture.setBreath(in: entity, amount: breath, isStill: isStill)
                case "stillwater-world":
                    StillwaterWorld.setMotion(in: entity, enabled: !isStill)
                    StillwaterWorld.releaseLantern(in: entity, minute: completedMinutes)
                default:
                    break
                }
            }
        } attachments: {
            Attachment(id: "session") { controls() }
        }
        .simultaneousGesture(SpatialTapGesture().targetedToEntity(where: .has(StillwaterSurface.self)).onEnded { event in
            let position = event.convert(event.location3D, from: .local, to: event.entity)
            StillwaterWorld.touch(event.entity, at: position)
        })
        .onDisappear {
            lakeActivation?.cancel()
            lakeActivation = nil
        }
    }
}

extension StillwaterGarden where Controls == EmptyView {
    init(breath: Double, isStill: Bool) {
        self.init(breath: breath, isStill: isStill) { EmptyView() }
    }
}

typealias GardenPoint = SIMD3<Float>
private let turn = 2 * Float.pi

/// Draws a small family of meshes once. Rake marks, stone strata, needles and lantern ribs
/// are real geometry, so their highlights and silhouettes change as the viewer moves.
@MainActor
enum GardenSculpture {
    static let name = "Stillwater sculpture"
    static let position = GardenPoint(0, 0.77, -2.13)
    private static let lanternName = "Paper lantern"

    static func make() -> Entity {
        let root = Entity()
        root.name = name
        var accessibility = AccessibilityComponent()
        accessibility.isAccessibilityElement = true
        accessibility.label = LocalizedStringResource("A pine and a glowing paper lantern stand above stones and raked sand.", table: "Stillwater")
        accessibility.traits = .image
        root.components.set(accessibility)
        let grain = Self.grain
        let sand = material(0xB3A798, roughness: 0.94, grain: grain)
        let patina = material(0x594F42, roughness: 0.41, metal: 0.75)
        let bronze = material(0xC39862, roughness: 0.43, metal: 0.55)
        let basalt = material(0x596462, roughness: 0.81, grain: grain)
        let slate = material(0x7A817C, roughness: 0.72, grain: grain)
        let shale = material(0x85928F, roughness: 0.85, grain: grain)
        let moss = material(0x71876D, roughness: 0.97, grain: grain)

        let earth = GardenSurface.dish()
        var stand = GardenMesh()
        for x: Float in [-0.72, 0.72] {
            for z: Float in [-0.25, 0.25] {
                let mortise: Float = -0.135
                let bed = StillwaterWatershed.bedHeight(x: position.x + x, z: position.z + z)
                let foot = bed - position.y - 0.05
                stand.timber(center: [x, (mortise + foot) / 2, z], size: [0.104, mortise - foot, 0.103])
            }
            stand.timber(center: [x, -0.166, 0], size: [0.13, 0.098, 0.83])
        }
        for z: Float in [-0.25, 0.25] {
            stand.timber(center: [0, -0.225, z], size: [1.64, 0.075, 0.074])
        }
        stand.add(to: root, material: material(0x776456, roughness: 0.86, grain: grain))
        earth.body.add(to: root, material: material(0x393F3B, roughness: 0.56, grain: grain))
        earth.sand.add(to: root, material: sand)
        earth.foot.add(to: root, material: patina)
        earth.rim.add(to: root, material: bronze)

        var ridges = GardenMesh()
        GardenSurface.rake(into: &ridges)
        ridges.add(to: root, material: material(0xBAAFA1, roughness: 0.95, grain: grain))

        var mossBeds = GardenMesh()
        mossBeds.stone(at: [-0.69, 0.016, -0.04], size: [0.39, 0.055, 0.25], seed: 2.1)
        mossBeds.stone(at: [0.66, 0.011, -0.16], size: [0.30, 0.048, 0.20], seed: 4.7)
        mossBeds.add(to: root, material: moss)

        var darkStones = GardenMesh()
        darkStones.stone(at: [-0.70, 0.12, -0.01], size: [0.22, 0.22, 0.17], seed: 1.6)
        darkStones.stone(at: [0.75, 0.074, -0.06], size: [0.17, 0.14, 0.11], seed: 3)
        darkStones.stone(at: [-0.023, 0.035, 0.29], size: [0.11, 0.073, 0.078], seed: 9.1)
        darkStones.add(to: root, material: basalt)

        var paleStones = GardenMesh()
        paleStones.stone(at: [-0.48, 0.060, 0.035], size: [0.15, 0.10, 0.13], seed: 4)
        paleStones.stone(at: [0.53, 0.057, -0.093], size: [0.13, 0.105, 0.13], seed: 7)
        paleStones.stone(at: [-0.15, 0.015, 0.28], size: [0.060, 0.04, 0.055], seed: 5)
        paleStones.add(to: root, material: slate)
        var shingles = GardenMesh()
        for rock in 0..<18 {
            let angle = Float(rock) * 2.39996
            let bank: GardenPoint = rock.isMultiple(of: 2) ? [-0.67, 0.02, -0.043] : [0.66, 0.017, -0.16]
            let center = bank + [0.26 * cos(angle), 0, 0.15 * sin(angle)]
            let scale = 0.022 + 0.014 * (1 + sin(3.4 * angle))
            shingles.stone(at: center, size: [scale, scale * 0.54, scale * 0.77], seed: angle)
        }
        shingles.add(to: root, material: shale)
        GardenPine.add(to: root, grain: grain)
        addLantern(to: root, bronze: bronze, patina: patina)
        return root
    }

    static func setBreath(in sculpture: Entity, amount: Double, isStill: Bool) {
        // All moving parts belong to the lamp. Neither the landscape nor its horizon moves.
        guard let paper = sculpture.children.first(where: { $0.name == lanternName }) else { return }
        let phase = isStill ? Float(0.5) : Float(min(max(amount, 0), 1))
        let scale = 0.93 + 0.15 * phase
        paper.scale = SIMD3(repeating: scale)
        paper.position.y = 0.455 + 0.012 * phase
        if #available(visionOS 2.0, *), let flame = paper.children.first(where: { $0 is PointLight }) as? PointLight {
            flame.light.intensity = 95 + 150 * phase
        }
    }

    private static func addLantern(to root: Entity, bronze: PhysicallyBasedMaterial, patina: PhysicallyBasedMaterial) {
        let center: GardenPoint = [0.68, 0.333, -0.21]
        let radius: Float = 0.324
        // A single open circle of weathered bronze supports the paper lantern.
        var hoop = GardenMesh()
        let points = (0...96).map { index -> GardenPoint in
            let angle = turn * Float(index) / 96
            return center + [radius * cos(angle), radius * sin(angle), 0]
        }
        hoop.tube(points: points, radii: Array(repeating: 0.010, count: points.count), sides: 7)
        hoop.tube(points: [center + [0, radius - 0.125, 0], center + [0, radius, 0]], radii: [0.0021, 0.0021], sides: 6)
        hoop.add(to: root, material: bronze)

        let globe = Entity()
        globe.name = lanternName
        globe.position = [center.x, 0.46, center.z]
        root.addChild(globe)
        var paper = GardenMesh()
        let paperRadius: Float = 0.106
        let height: Float = 0.116
        func paperPoint(_ u: Float, _ v: Float) -> GardenPoint {
            let angle = u * turn
            let latitude = (v - 0.5) * 2.65
            let ripple: Float = 1 + 0.016 * cos(v * turn * 10)
            let radius = paperRadius * cos(latitude) * ripple
            return [radius * cos(angle), height * sin(latitude), radius * sin(angle)]
        }
        paper.patch(columns: 64, rows: 40, point: paperPoint)
        var washi = material(0xF2D8AB, roughness: 0.93)
        washi.emissiveColor = .init(color: UIColor(red: 1, green: 0.77, blue: 0.48, alpha: 1))
        washi.emissiveIntensity = 0.55
        paper.add(to: globe, material: washi)
        if #available(visionOS 2.0, *) {
            let flame = PointLight()
            flame.light.color = UIColor(red: 1, green: 0.78, blue: 0.55, alpha: 1)
            flame.light.attenuationRadius = 1.4
            flame.light.intensity = 160
            globe.addChild(flame)
        }

        var bamboo = GardenMesh()
        for row in 0...10 {
            let y = Float(row) / 10
            let curve = (0...64).map { paperPoint(Float($0) / 64, y) }
            let thickness: Float = (row == 0 || row == 10) ? 0.004 : 0.0015
            bamboo.tube(points: curve, radii: Array(repeating: thickness, count: curve.count), sides: 5)
        }
        bamboo.add(to: globe, material: patina)
    }

    static func material(_ hex: Int, roughness: Float, metal: Float = 0, grain: TextureResource? = nil) -> PhysicallyBasedMaterial {
        let tint = UIColor(
            red: CGFloat((hex >> 16) & 255) / 255,
            green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255,
            alpha: 1
        )
        var material = PhysicallyBasedMaterial()
        material.baseColor = .init(tint: tint, texture: grain.map { .init($0) })
        material.roughness = .init(floatLiteral: roughness)
        material.metallic = .init(floatLiteral: metal)
        return material
    }

    /// Neutral mineral grain, repeated on stone and sand. Built locally and mipmapped to keep
    /// its finest flecks from sparkling at viewing distance.
    static let grain: TextureResource? = makeGrainTexture()

    private static func makeGrainTexture() -> TextureResource? {
        let side = 192
        var bytes: [UInt8] = []
        bytes.reserveCapacity(side * side * 4)
        var noise: UInt32 = 73
        for row in 0..<side {
            let y = Float(row) * turn / Float(side)
            for column in 0..<side {
                let x = Float(column) * turn / Float(side)
                noise = noise &* 1_664_525 &+ 1_013_904_223
                let grain = Float(noise >> 24) / 255
                let strata = sin(y * 6 + sin(2 * x) + 0.4 * sin(4 * x + y))
                let fleck = sin(19 * x + 1.8 * sin(9 * y)) * cos(14 * y + 1.2 * sin(8 * x))
                let vein = pow(max(0, strata), 18)
                let tone = UInt8(clamping: Int(184 + 38 * grain + 15 * strata + 13 * sin(3 * x + 2 * y) + 12 * fleck + 9 * vein))
                bytes.append(contentsOf: [tone, tone, tone, 255])
            }
        }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData),
              let image = CGImage(width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32,
                                  bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
        else { return nil }
        return try? TextureResource.generate(from: image, options: .init(semantic: .color))
    }
}

private enum GardenSurface {
    private static let width: Float = 1.28
    private static let depth: Float = 0.71

    /// The plan is a gently lobed oval. The foot recedes under the vessel like a ceramic suiban.
    private static func outline(angle: Float, inset: Float, height: Float) -> GardenPoint {
        let edge = 1 + 0.027 * sin(3 * angle + 0.7) - 0.018 * cos(2 * angle)
        return [width * edge * inset * cos(angle), height, depth * edge * inset * sin(angle)]
    }

    static func dish() -> (body: GardenMesh, sand: GardenMesh, rim: GardenMesh, foot: GardenMesh) {
        var shell = GardenMesh()
        let profile: [(Float, Float)] = [
            (0.001, -0.102), (0.89, -0.102), (0.95, -0.084), (0.993, -0.052),
            (1, -0.021), (1, 0.001), (0.995, 0.011), (0.977, 0.009), (0.97, -0.004)
        ]
        func lathe(_ profile: [(Float, Float)], into mesh: inout GardenMesh) {
            mesh.patch(columns: 120, rows: profile.count - 1) { u, v in
                let index = min(Int((v * Float(profile.count - 1)).rounded()), profile.count - 1)
                return outline(angle: u * turn, inset: profile[index].0, height: profile[index].1)
            }
        }
        lathe(profile, into: &shell)
        var rim = GardenMesh()
        lathe([(1.0005, -0.022), (1.0005, -0.017)], into: &rim)
        var foot = GardenMesh()
        lathe([(0.001, -0.16), (0.72, -0.16), (0.74, -0.15), (0.76, -0.098)], into: &foot)
        var sand = GardenMesh()
        sand.patch(columns: 120, rows: 14) { u, v in
            outline(angle: u * turn, inset: max(0.0001, 1 - v) * 0.98, height: 0)
        }
        return (shell, sand, rim, foot)
    }

    private struct Island {
        let x: Float, z: Float, rx: Float, rz: Float
        let circles: Int

    }

    static func rake(into mesh: inout GardenMesh) {
        let islands = [
            Island(x: -0.68, z: -0.037, rx: 0.37, rz: 0.21, circles: 5),
            Island(x: 0.66, z: -0.16, rx: 0.26, rz: 0.165, circles: 4),
            Island(x: -0.05, z: 0.29, rx: 0.115, rz: 0.08, circles: 3)
        ]
        for island in islands {
            for ring in 0..<island.circles {
                let rx = island.rx + Float(ring) * 0.025
                let rz = island.rz + Float(ring) * 0.025
                let path = (0...86).map { step -> GardenPoint in
                    let a = turn * Float(step) / 86
                    let wobble = 1 + 0.032 * sin(a * 3 + 0.4)
                    return [island.x + rx * wobble * cos(a), 0.0009, island.z + rz * wobble * sin(a)]
                }
                mesh.ridge(path)
            }
        }
        for line in -26...26 {
            var path: [GardenPoint] = []
            for sample in 0...176 {
                let x = (Float(sample) / 176 - 0.5) * width * 2
                let z = Float(line) * 0.032 + 0.068 * sin(2.8 * x + Float(line) * 0.045)
                let a = atan2f(z / depth, x / width)
                let edge = outline(angle: a, inset: 0.968, height: 0)
                let isInDish = hypotf(x, z) < hypotf(edge.x, edge.z)
                let outsideIslands = islands.allSatisfy { island in
                    let outer = Float(island.circles) * 0.025
                    return hypotf((x - island.x) / (island.rx + outer), (z - island.z) / (island.rz + outer)) > 1
                }
                if isInDish && outsideIslands {
                    path.append([x, 0.0009, z])
                } else if !path.isEmpty {
                    mesh.ridge(path)
                    path.removeAll(keepingCapacity: true)
                }
            }
            mesh.ridge(path)
        }
    }
}

private enum GardenPine {
    /// An open, windswept silhouette. Needles and fine twigs are batched into three meshes.
    @MainActor static func add(to root: Entity, grain: TextureResource?) {
        let base: GardenPoint = [-0.82, 0.024, -0.13]
        var bark = GardenMesh()
        func limb(_ points: [GardenPoint], _ radii: [Float]) {
            bark.tube(points: points.map { base + $0 }, radii: radii, sides: 8)
        }
        limb([[0, 0, 0], [-0.032, 0.106, -0.008], [-0.094, 0.19, 0.018],
              [-0.075, 0.29, -0.008], [-0.13, 0.39, 0], [-0.195, 0.485, -0.012],
              [-0.16, 0.55, -0.012]], [0.043, 0.034, 0.029, 0.023, 0.016, 0.011, 0.004])
        let pads: [(fork: GardenPoint, tip: GardenPoint, span: Float)] = [
            ([-0.072, 0.25, 0], [-0.28, 0.27, 0.056], 0.17),
            ([-0.10, 0.31, 0], [0.073, 0.315, -0.047], 0.154),
            ([-0.14, 0.396, 0], [-0.32, 0.405, -0.037], 0.14),
            ([-0.155, 0.423, -0.005], [0.010, 0.438, 0.043], 0.126),
            ([-0.18, 0.493, 0], [-0.23, 0.509, 0.045], 0.127),
            ([-0.17, 0.51, -0.01], [-0.145, 0.56, -0.032], 0.115)
        ]
        var shoots = GardenMesh()
        for (index, pad) in pads.enumerated() {
            let elbow = (pad.fork + pad.tip) / 2 - [0, 0.026, 0]
            limb([pad.fork, elbow, pad.tip], [0.013, 0.008, 0.003])
            for fork in 0..<8 {
                let a = Float(fork) * 2.39996 + Float(index)
                let out = GardenPoint(cos(a), 0, sin(a))
                let transverse = GardenPoint(-out.z, 0, out.x)
                let reach = pad.span * (0.32 + 0.36 * abs(cos(a * 2)))
                let end = pad.tip + out * reach + [0, 0.022 * sin(a), 0]
                limb([pad.tip - [0, 0.017, 0], end], [0.003, 0.001])
                for cluster in 0..<4 {
                    let k = Float(cluster)
                    let start = base + end - out * (k * 0.012)
                    let len = pad.span * (0.52 + 0.31 * cos(a + k * 2.1))
                    let direction = simd_normalize(out + transverse * ((k - 1.5) * 0.76) + [0, 0.22 + 0.46 * sin(a + k), 0])
                    shoots.frond(from: start, to: start + direction * len, width: len * 0.66, roll: 0.45 + k * 0.91 + sin(a) * 0.55)
                }
            }
        }
        bark.add(to: root, material: GardenSculpture.material(0x776B59, roughness: 0.94, grain: grain))
        shoots.add(to: root, material: PineNeedles.material)
    }
}

/// A pine spray is a bent strip carrying a cutout of individual needles. Sprays fan out
/// on different axes from each twig, preserving gaps, depth and a feathery silhouette.
@MainActor
enum PineNeedles {
    static let material: PhysicallyBasedMaterial = {
        var material = GardenSculpture.material(0xCDDCCE, roughness: 0.92)
        guard let texture = needleTexture() else { return material }
        material.baseColor.texture = .init(texture)
        material.emissiveColor = .init(color: UIColor(white: 0.47, alpha: 1), texture: .init(texture))
        material.emissiveIntensity = 0.38
        material.blending = .transparent(opacity: .init(floatLiteral: 1))
        material.opacityThreshold = 0.26
        material.faceCulling = .none
        return material
    }()

    private static func needleTexture() -> TextureResource? {
        let width = 320, height = 480
        guard let canvas = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                     bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                     bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        canvas.setLineCap(.round)
        var state: UInt32 = 811
        func sample() -> CGFloat {
            state = state &* 1_664_525 &+ 1_013_904_223
            return CGFloat(state >> 8) / 16_777_215
        }
        func line(_ x: CGFloat, _ y: CGFloat, _ ex: CGFloat, _ ey: CGFloat, _ thickness: CGFloat) {
            canvas.setLineWidth(thickness)
            canvas.move(to: CGPoint(x: x, y: y))
            canvas.addLine(to: CGPoint(x: ex, y: ey))
            canvas.strokePath()
        }
        func shoot(x: CGFloat, y: CGFloat, length: CGFloat, dx: CGFloat, dy: CGFloat, light: CGFloat) {
            canvas.setStrokeColor(red: 0.46, green: 0.38, blue: 0.26, alpha: 1)
            line(x, y, x + dx * length, y + dy * length, 2.9)
            for i in 0..<164 {
                let t = CGFloat(i) / 164
                let sign: CGFloat = i.isMultiple(of: 2) ? -1 : 1
                let reach = (7.0 + 11 * sample()) * (1.05 - 0.32 * t)
                let flank = reach * sign * (0.70 + 0.4 * sample())
                let advance = reach * (0.45 + 0.65 * sample())
                let bx = x + dx * t * length
                let by = y + dy * t * length
                let ex = bx + dx * advance - dy * flank
                let ey = by + dy * advance + dx * flank
                let value = light + 0.12 * sample() + 0.19 * t
                canvas.setStrokeColor(red: 0.13 + value * 0.48, green: 0.23 + value * 0.59, blue: 0.21 + value * 0.51, alpha: 1)
                line(bx, by, ex, ey, 1.65 + 1.35 * sample())
            }
        }
        for i in 0..<25 {
            let t = CGFloat(i) / 25
            let sign: CGFloat = i.isMultiple(of: 2) ? -1 : 1
            let bx = 157 + t * 7 + 5 * sin(t * 4.2)
            let by = 13 + 386 * t
            let size = (68 + 65 * sin(t * .pi)) * (0.87 + 0.16 * sample())
            let a = (0.58 + 0.57 * sample()) * sign
            shoot(x: bx, y: by, length: size, dx: sin(a), dy: cos(a), light: 0.13 + 0.35 * sample())
        }
        shoot(x: 161, y: 324, length: 116, dx: 0.09, dy: 0.996, light: 0.44)
        guard let image = canvas.makeImage() else { return nil }
        return try? TextureResource.generate(from: image, options: .init(semantic: .color))
    }
}

extension GardenMesh {
    mutating func frond(from base: GardenPoint, to tip: GardenPoint, width: Float, roll: Float) {
        let axis = simd_normalize(tip - base)
        let cross = simd_cross(axis, GardenPoint(0, 1, 0))
        let across = simd_length_squared(cross) > 0.001 ? simd_normalize(cross) : GardenPoint(1, 0, 0)
        let side = across * cos(roll) + simd_cross(axis, across) * sin(roll)
        let first = coordinates.count
        patch(columns: 2, rows: 3) { u, v in
            let dip = (1 - abs(2 * u - 1)) * sin(v * .pi) * width * 0.22
            let bow = sin(v * .pi) * width * 0.19
            return base + (tip - base) * v + side * ((u - 0.5) * width) + [0, dip - bow, 0]
        }
        for i in first..<coordinates.count { coordinates[i].y = 1 - coordinates[i].y }
    }
}

/// Batches unrelated patches using one material into a single draw mesh.
/// Patches are wound with the row tangent crossed into the column tangent.
struct GardenMesh {
    var vertices: [GardenPoint] = []
    var coordinates: [SIMD2<Float>] = []
    var indices: [UInt32] = []

    mutating func patch(columns: Int, rows: Int, point: (Float, Float) -> GardenPoint) {
        let start = UInt32(vertices.count)
        let stride = UInt32(columns + 1)
        for row in 0...rows {
            let v = Float(row) / Float(rows)
            for column in 0...columns {
                let u = Float(column) / Float(columns)
                vertices.append(point(u, v))
                coordinates.append([u, v])
                if column < columns && row < rows {
                    let a = start + UInt32(row) * stride + UInt32(column)
                    indices.append(contentsOf: [a, a + stride, a + 1, a + 1, a + stride, a + stride + 1])
                }
            }
        }
    }

    mutating func stone(at center: GardenPoint, size: GardenPoint, seed: Float, columns: Int = 22, rows: Int = 12) {
        patch(columns: columns, rows: rows) { u, v in
            let angle = u * turn
            let latitude = (v - 0.5) * .pi
            let shell = pow(max(cos(latitude), 0), 0.76)
            let noise = 1 + 0.080 * sin(3 * angle + seed) + 0.055 * cos(5 * angle - seed + v * 1.8)
            let rawY = sin(latitude)
            let y = copysignf(pow(abs(rawY), 0.81), rawY)
            let x = shell * noise * cos(angle) + y * 0.135 * sin(seed)
            let z = shell * noise * sin(angle) + y * 0.085 * cos(seed)
            let crown = y + 0.125 * x - 0.064 * z + 0.024 * sin(angle * 4 + seed) * shell
            return center + size * [x, crown, z]
        }
    }

    mutating func timber(center: GardenPoint, size: GardenPoint) {
        let section: [SIMD2<Float>] = [
            [1, 0.86], [0.86, 1], [-0.86, 1], [-1, 0.86],
            [-1, -0.86], [-0.86, -1], [0.86, -1], [1, -0.86], [1, 0.86]
        ]
        let profile: [(y: Float, radius: Float)] = [(-1, 0.001), (-1, 1), (1, 1), (1, 0.001)]
        patch(columns: 8, rows: 3) { u, v in
            let corner = section[Int((u * 8).rounded())]
            let end = profile[Int((v * 3).rounded())]
            return center + size * 0.5 * [corner.x * end.radius, end.y, corner.y * end.radius]
        }
    }

    mutating func ridge(_ points: [GardenPoint]) {
        guard points.count > 1 else { return }
        patch(columns: 4, rows: points.count - 1) { u, v in
            let index = Int((v * Float(points.count - 1)).rounded())
            let tangent = points[min(index + 1, points.count - 1)] - points[max(index - 1, 0)]
            let across = simd_normalize(GardenPoint(-tangent.z, 0, tangent.x))
            let angle = .pi * u
            return points[index] + across * (0.005 * cos(angle)) + [0, 0.0048 * sin(angle), 0]
        }
    }

    mutating func tube(points: [GardenPoint], radii: [Float], sides: Int) {
        guard points.count > 1, points.count == radii.count else { return }
        patch(columns: sides, rows: points.count - 1) { u, v in
            let i = Int((v * Float(points.count - 1)).rounded())
            let tangent = simd_normalize(points[min(i + 1, points.count - 1)] - points[max(i - 1, 0)])
            let reference: GardenPoint = abs(tangent.z) < 0.86 ? [0, 0, 1] : [1, 0, 0]
            let a = simd_normalize(simd_cross(reference, tangent))
            let b = simd_cross(a, tangent)
            return points[i] + (a * cos(u * turn) + b * sin(u * turn)) * radii[i]
        }
    }

    @MainActor func add(to root: Entity, material: PhysicallyBasedMaterial) {
        guard !indices.isEmpty else { return }
        var normals = Array(repeating: GardenPoint.zero, count: vertices.count)
        for i in stride(from: 0, to: indices.count, by: 3) {
            let a = Int(indices[i]), b = Int(indices[i + 1]), c = Int(indices[i + 2])
            let face = simd_cross(vertices[b] - vertices[a], vertices[c] - vertices[a])
            normals[a] += face
            normals[b] += face
            normals[c] += face
        }
        var descriptor = MeshDescriptor()
        descriptor.positions = .init(vertices)
        descriptor.normals = .init(normals.map { simd_length_squared($0) > 1e-16 ? simd_normalize($0) : [0, 1, 0] })
        descriptor.textureCoordinates = .init(coordinates)
        descriptor.primitives = .triangles(indices)
        if let mesh = try? MeshResource.generate(from: [descriptor]) {
            root.addChild(ModelEntity(mesh: mesh, materials: [material]))
        }
    }
}
#endif
