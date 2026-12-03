#if os(visionOS)
import RealityKit
import UIKit

/// A small school in world coordinates. Time comes from the garden's render system so
/// stopping that clock also holds the fish, tails and fins at their last poses.
@MainActor
enum StillwaterKoi {
    private typealias Point = SIMD3<Float>
    private static let tau = Float.pi * 2

    private struct SwimPath {
        let center: SIMD2<Float>
        let radii: SIMD2<Float>
        let speed: Float
        let offset: Float
        let scale: Float
        let depth: Float
    }

    private static let paths = [
        SwimPath(center: [-1.13, -2.74], radii: [0.69, 0.66], speed: 0.071, offset: 2.84, scale: 1.12, depth: 0.12),
        SwimPath(center: [1.11, -2.76], radii: [0.76, 0.54], speed: -0.079, offset: 0.33, scale: 0.90, depth: 0.23),
        SwimPath(center: [0.20, -1.82], radii: [1.18, 0.36], speed: 0.061, offset: 1.87, scale: 1.02, depth: 0.16)
    ]

    static func make() -> Entity {
        let school = Entity()
        school.name = "Stillwater koi"
        let shadowMaterial = softShadow()
        let projection = MeshResource.generatePlane(width: 0.34, depth: 0.79)
        for (variety, path) in paths.enumerated() {
            let swimmer = Entity()
            let fish = makeFish(variety)
            fish.scale = .init(repeating: path.scale)
            swimmer.addChild(fish)
            if let shadowMaterial {
                swimmer.addChild(ModelEntity(mesh: projection, materials: [shadowMaterial]))
            }
            school.addChild(swimmer)
        }
        update(school, time: 0)
        return school
    }

    static func update(_ school: Entity, time: Float) {
        for (index, swimmer) in school.children.enumerated() {
            guard let fish = swimmer.children.first else { continue }
            let i = Float(index)
            let path = paths[index]
            let angle = time * path.speed + path.offset
            // The outer two fish flank the ceramic tray. The smaller fish swims nearer the viewer.
            let x = path.center.x + path.radii.x * cos(angle)
            let z = path.center.y + path.radii.y * sin(angle)
            let tailbeat = time * (2.25 + 0.15 * i) + i * 1.4

            let depth = path.depth + 0.028 * sin(2 * angle + i)
            fish.position = [x, StillwaterWatershed.waterLevel - depth, z]
            let heading = atan2(-path.radii.x * sin(angle) * path.speed, path.radii.y * cos(angle) * path.speed)
            fish.orientation = simd_quatf(angle: heading + 0.024 * sin(tailbeat), axis: [0, 1, 0])
                * simd_quatf(angle: 0.036 * cos(tailbeat * 0.5), axis: [0, 0, 1])

            if swimmer.children.count > 1 {
                // Moonlight falls from the right rear. Project the soft silhouette onto
                // the local slope, separating the back, the waterline and the bottom.
                let bottom = StillwaterWatershed.bedHeight(x: x, z: z)
                let separation = fish.position.y - bottom
                let sx = x - 0.55 * separation, sz = z + 0.39 * separation
                let floor = StillwaterWatershed.bedHeight(x: sx, z: sz)
                let slopeX = (StillwaterWatershed.bedHeight(x: sx + 0.02, z: sz) - floor) / 0.02
                let slopeZ = (StillwaterWatershed.bedHeight(x: sx, z: sz + 0.02) - floor) / 0.02
                let shadow = swimmer.children[1]
                shadow.position = [sx, floor + 0.011, sz]
                shadow.orientation = simd_quatf(from: [0, 1, 0], to: simd_normalize([-slopeX, 1, -slopeZ]))
                    * simd_quatf(angle: heading, axis: [0, 1, 0])
                shadow.scale = .init(repeating: path.scale * (0.96 + 0.48 * separation))
            }

            for fin in fish.children {
                switch fin.name {
                case "tail":
                    fin.orientation = simd_quatf(angle: 0.35 * sin(tailbeat), axis: [0, 1, 0])
                case "left", "right":
                    let side: Float = fin.name == "left" ? -1 : 1
                    fin.orientation = simd_quatf(angle: side * (0.08 + 0.13 * sin(tailbeat * 0.5 + side)), axis: [0, 0, 1])
                default:
                    break
                }
            }
        }
    }

    private static func softShadow() -> UnlitMaterial? {
        let width = 64, height = 128
        var rgba = [UInt8](repeating: 0, count: width * height * 4)
        for row in 0..<height {
            let z = (Float(row) + 0.5) * 2 / Float(height) - 1
            let belly = 0.39 + 0.14 * cos(.pi * (z + 0.2))
            for column in 0..<width {
                let x = (Float(column) + 0.5) * 2 / Float(width) - 1
                let radius = (x / belly) * (x / belly) + (z / 0.87) * (z / 0.87)
                let opacity = min(1, max(0, 1 - radius))
                rgba[(row * width + column) * 4 + 3] = UInt8(114 * opacity * opacity)
            }
        }
        guard let provider = CGDataProvider(data: Data(rgba) as CFData),
              let image = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                                  bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent),
              let texture = try? TextureResource.generate(from: image, options: .init(semantic: .color))
        else { return nil }
        var shadow = UnlitMaterial()
        // Transparent texels must leave the gravel behind the projection visible.
        if #available(visionOS 2, *) { shadow.writesDepth = false }
        else { shadow.opacityThreshold = 0.008 }
        shadow.color = .init(tint: .white, texture: .init(texture))
        shadow.blending = .transparent(opacity: .init(floatLiteral: 1))
        return shadow
    }

    private static func makeFish(_ variety: Int) -> Entity {
        let fish = Entity()
        let finColor: UInt32 = [0xEDDABC, 0xE8BB6B, 0xDFD6CC][variety]
        var fins = pigment(finColor, roughness: 0.57)
        fins.faceCulling = .none
        fins.blending = .transparent(opacity: .init(floatLiteral: 0.83))
        let rays = pigment([0xBFAE92, 0xB88D55, 0xA6A49B][variety], roughness: 0.6)
        let skin = skinMaterial(variety)
        let body = Patch.mesh(columns: 52, rows: 40, at: { t, v in
            let section = profile(t)
            return [-sin(tau * v) * section.width,
                    section.lift - cos(tau * v) * section.height,
                    (t - 0.5) * 0.48]
        })
        fish.addChild(body.entity(material: skin))

        let dorsal = Patch.mesh(columns: 24, rows: 3) { u, v in
            let t = 0.19 + 0.49 * u
            let section = profile(t)
            let crest = 0.039 * pow(max(0, sin(.pi * u)), 0.75) * (0.55 + 0.65 * u)
            return [0.006 * sin(.pi * u) * v,
                    section.lift + section.height - 0.003 + crest * v,
                    (t - 0.5) * 0.48 - 0.022 * v * sin(.pi * u)]
        }
        fish.addChild(dorsal.entity(material: fins))

        let tail = Entity()
        tail.name = "tail"
        tail.position = [0, -0.004, -0.231]
        func tailPoint(_ fan: Float, _ extensionAmount: Float) -> Point {
            let across = 2 * fan - 1
            let fork = 0.088 + 0.070 * pow(abs(across), 1.45)
            let sweep = 0.030 * sin(.pi * extensionAmount) * (1 - 0.5 * across * across)
            return [sweep + extensionAmount * (0.033 * across + 0.003 * sin(fan * 8 * .pi)),
                    across * (0.012 + 0.064 * extensionAmount),
                    -extensionAmount * fork]
        }
        tail.addChild(Patch.mesh(columns: 18, rows: 6, at: tailPoint).entity(material: fins))
        addRays(to: tail, count: 9, point: tailPoint, material: rays)
        fish.addChild(tail)

        for side: Float in [-1, 1] {
            let fin = Entity()
            fin.name = side < 0 ? "left" : "right"
            fin.position = [side * 0.065, -0.004, 0.068]
            func finPoint(_ fan: Float, _ extensionAmount: Float) -> Point {
                let a = 0.30 + fan * 1.20
                let length = 0.080 + 0.023 * sin(.pi * fan)
                return [side * cos(a) * length * extensionAmount,
                        -0.007 * extensionAmount + 0.003 * cos(fan * 8 * .pi) * extensionAmount,
                        -sin(a) * length * extensionAmount - 0.026 * fan]
            }
            fin.addChild(Patch.mesh(columns: 20, rows: 5, at: finPoint).entity(material: fins))
            addRays(to: fin, count: 6, point: finPoint, material: rays)
            fish.addChild(fin)
        }

        // Koi eyes sit on either side of the blunt head, ahead of the gill cover.
        let sphere = MeshResource.generateSphere(radius: 1)
        let snout = ModelEntity(mesh: sphere, materials: [pigment([0xEADCC7, 0xD6A658, 0xE4DCCD][variety], roughness: 0.49)])
        snout.position = [0, -0.008, 0.237]
        snout.scale = [0.019, 0.012, 0.012]
        fish.addChild(snout)
        let iris = pigment(0xAD946A, roughness: 0.39)
        let pupil = pigment(0x172224, roughness: 0.20)
        let glint = pigment(0xFFF4D5, roughness: 0.38)
        var barbels = Patch()
        for side: Float in [-1, 1] {
            func eye(_ color: PhysicallyBasedMaterial, at point: Point, scale: Point) {
                let piece = ModelEntity(mesh: sphere, materials: [color])
                piece.position = point
                piece.scale = scale
                fish.addChild(piece)
            }
            eye(iris, at: [side * 0.043, 0.015, 0.170], scale: [0.011, 0.012, 0.012])
            eye(pupil, at: [side * 0.049, 0.018, 0.173], scale: [0.008, 0.008, 0.009])
            eye(glint, at: [side * 0.051, 0.023, 0.177], scale: .init(repeating: 0.0025))

            let start: Point = [side * 0.024, -0.012, 0.208]
            let bend: Point = [side * 0.032, -0.017, 0.226]
            barbels.addRay(from: start, to: bend, radius: 0.0017)
            barbels.addRay(from: bend, to: [side * 0.045, -0.024, 0.224], radius: 0.0012)
        }
        fish.addChild(barbels.entity(material: fins))
        return fish
    }

    /// Width and height fit the caudal peduncle, shoulder and rounded snout separately.
    private static func profile(_ t: Float) -> (width: Float, height: Float, lift: Float) {
        let sections = bodySections
        let scaled = t * Float(sections.count - 1)
        let index = min(Int(scaled), sections.count - 2)
        let s = scaled - Float(index)
        let p0 = sections[max(0, index - 1)]
        let p1 = sections[index], p2 = sections[index + 1]
        let p3 = sections[min(sections.count - 1, index + 2)]
        // Cubic interpolation keeps the highlight continuous across the shoulder.
        let tangent1 = (p2 - p0) * 0.5, tangent2 = (p3 - p1) * 0.5
        let shape = p1 + s * (tangent1 + s * (3 * (p2 - p1) - 2 * tangent1 - tangent2
                                              + s * (2 * (p1 - p2) + tangent1 + tangent2)))
        return (shape.x, shape.y, shape.z)
    }

    private static let bodySections: [Point] = [
        [0.001, 0.003, -0.005], [0.017, 0.019, -0.003], [0.026, 0.028, 0],
        [0.042, 0.042, 0.004], [0.061, 0.054, 0.008], [0.073, 0.062, 0.010],
        [0.080, 0.066, 0.011], [0.078, 0.062, 0.008], [0.065, 0.053, 0.004],
        [0.043, 0.040, 0], [0.015, 0.010, -0.009]
    ]

    private static func addRays(to parent: Entity, count: Int,
                                point: (Float, Float) -> Point, material: PhysicallyBasedMaterial) {
        var rays = Patch()
        for index in 0..<count {
            let ray = Float(index) / Float(count - 1)
            rays.addRay(from: point(ray, 0.12), to: point(ray, 0.94), radius: 0.00085)
        }
        parent.addChild(rays.entity(material: material))
    }

    private static func pigment(_ hex: UInt32, roughness: Float) -> PhysicallyBasedMaterial {
        let tone = color(hex)
        var material = PhysicallyBasedMaterial()
        material.baseColor = .init(tint: tone)
        material.roughness = .init(floatLiteral: roughness)
        material.emissiveColor = .init(color: tone)
        material.emissiveIntensity = 0.14
        return material
    }

    nonisolated private static func color(_ hex: UInt32) -> UIColor {
        .init(red: CGFloat((hex >> 16) & 255) / 255,
              green: CGFloat((hex >> 8) & 255) / 255,
              blue: CGFloat(hex & 255) / 255, alpha: 1)
    }

    private static func skinMaterial(_ variety: Int) -> PhysicallyBasedMaterial {
        var skin = pigment([0xEDDCC9, 0xD6AC5E, 0xDEDCD5][variety], roughness: 0.40)
        guard let paintedSkin = skinTexture(variety) else { return skin }
        skin.baseColor = .init(tint: .white, texture: .init(paintedSkin))
        skin.emissiveColor = .init(color: .white, texture: .init(paintedSkin))
        skin.emissiveIntensity = 0.20
        return skin
    }

    /// Paint the dorsal islands in the fish's UV space. The left and right edges are
    /// tail and nose, while the seam runs down the unmarked belly.
    private static func skinTexture(_ variety: Int) -> TextureResource? {
        let size = CGSize(width: 512, height: 256)
        guard let cg = CGContext(data: nil, width: Int(size.width), height: Int(size.height),
                                 bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                 bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        let base: UInt32 = [0xF3E6D5, 0xDEA953, 0xEEE6D8][variety]
        cg.setFillColor(color(base).cgColor)
        cg.fill(CGRect(origin: .zero, size: size))

        func spot(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ seed: CGFloat, _ tone: UInt32) {
            let outline = CGMutablePath()
            let points = (0..<18).map { k -> CGPoint in
                let a = CGFloat(k) * .pi / 9
                let r = 1 + 0.16 * sin(3 * a + seed) + 0.09 * cos(5 * a - seed)
                return CGPoint(x: x + cos(a) * width * r, y: y + sin(a) * height * r)
            }
            outline.move(to: points[0])
            for index in points.indices {
                let p0 = points[(index + 17) % 18], p1 = points[index]
                let p2 = points[(index + 1) % 18], p3 = points[(index + 2) % 18]
                outline.addCurve(to: p2,
                    control1: CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6),
                    control2: CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6))
            }
            outline.closeSubpath()
            cg.setFillColor(color(tone).cgColor)
            cg.addPath(outline)
            cg.fillPath()
        }

        if variety == 1 {
            spot(240, 128, 170, 23, 4, 0xD29C43)
            spot(397, 126, 56, 16, 2, 0xE8B655)
        } else {
            spot(109, 133, 43, 27, 1, 0xBF412D)
            spot(218, 117, 57, 41, 4, 0xCC4D31)
            spot(341, 143, 63, 42, 6, 0xD25534)
            spot(429, 122, 30, 22, 3, 0xB93E2D)
            if variety == 2 {
                spot(160, 107, 26, 22, 5, 0x303C3D)
                spot(266, 147, 43, 25, 1, 0x273334)
                spot(370, 105, 22, 28, 4, 0x33413D)
            }
        }

        // Offset rows of scallops are strongest on the golden fish, light on the white skin.
        cg.setLineWidth(variety == 1 ? 1.6 : 1)
        cg.setStrokeColor(color(variety == 1 ? 0x885F3B : 0x6F7061).withAlphaComponent(variety == 1 ? 0.47 : 0.20).cgColor)
        for row in 0..<22 {
            let y = CGFloat(row) * 12
            for column in 0..<29 {
                let x = CGFloat(column) * 14 + CGFloat(row % 2) * 7
                cg.move(to: CGPoint(x: x + 6, y: y - 6))
                cg.addQuadCurve(to: CGPoint(x: x + 6, y: y + 6), control: CGPoint(x: x - 4, y: y))
            }
        }
        cg.strokePath()
        guard let cgImage = cg.makeImage() else { return nil }
        return try? TextureResource.generate(from: cgImage, options: .init(semantic: .color))
    }

    private struct Patch {
        var positions: [Point] = []
        var normals: [Point] = []
        var uv: [SIMD2<Float>] = []
        var indices: [UInt32] = []

        static func mesh(columns: Int, rows: Int, at: (Float, Float) -> Point) -> Self {
            var mesh = Patch()
            let stride = columns + 1
            for row in 0...rows {
                let v = Float(row) / Float(rows)
                for column in 0...columns {
                    let u = Float(column) / Float(columns)
                    mesh.positions.append(at(u, v))
                    mesh.uv.append([u, v])
                    mesh.normals.append(.zero)
                }
            }
            for row in 0..<rows {
                for column in 0..<columns {
                    let a = row * stride + column, b = a + 1
                    let c = a + stride, d = c + 1
                    mesh.triangle(a, b, c)
                    mesh.triangle(b, d, c)
                }
            }
            mesh.normals = mesh.normals.map { simd_length_squared($0) > 1e-12 ? simd_normalize($0) : [0, 1, 0] }
            return mesh
        }

        private mutating func triangle(_ a: Int, _ b: Int, _ c: Int) {
            let face = simd_cross(positions[b] - positions[a], positions[c] - positions[a])
            for index in [a, b, c] {
                normals[index] += face
                indices.append(UInt32(index))
            }
        }

        mutating func addRay(from a: Point, to b: Point, radius: Float) {
            let tangent = simd_normalize(b - a)
            let axis = abs(tangent.y) < 0.9 ? Point(0, 1, 0) : Point(1, 0, 0)
            let u = simd_normalize(simd_cross(tangent, axis))
            let v = simd_cross(tangent, u)
            let base = UInt32(positions.count)
            let sides = 5
            for (center, thickness) in [(a, radius), (b, radius * 0.45)] {
                for j in 0..<sides {
                    let angle = tau * Float(j) / Float(sides)
                    let normal = cos(angle) * u + sin(angle) * v
                    positions.append(center + thickness * normal)
                    normals.append(normal)
                    uv.append(.zero)
                }
            }
            for j in 0..<sides {
                let first = base + UInt32(j), next = base + UInt32((j + 1) % sides)
                let farFirst = first + UInt32(sides), farNext = next + UInt32(sides)
                indices.append(contentsOf: [first, next, farFirst, next, farNext, farFirst])
            }
        }

        func entity(material: PhysicallyBasedMaterial) -> ModelEntity {
            var surface = MeshDescriptor()
            surface.positions = .init(positions)
            surface.normals = .init(normals)
            surface.textureCoordinates = .init(uv)
            surface.primitives = .triangles(indices)
            guard let mesh = try? MeshResource.generate(from: [surface]) else { return ModelEntity() }
            return ModelEntity(mesh: mesh, materials: [material])
        }
    }
}
#endif
