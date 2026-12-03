#if os(visionOS)
import Metal
import RealityKit
import UIKit

@MainActor
protocol StillwaterWaveSurface {
    func update(time: Float)
}

@MainActor
enum StillwaterWatershed {
    // The skyline meets the photograph at 56% of its height. The lower half is mapped onto
    // a horizontal water surface, so nearby reflections sit beneath the viewer's feet.
    private static let horizon: Float = 0.56
    private static let eyeHeight: Float = 1.45

    static let waterLevel: Float = 0.10

    static func sky(material: UnlitMaterial) -> Entity {
        let slices = 128
        let rows = 52
        var points = [SIMD3<Float>]()
        var uv = [SIMD2<Float>]()
        for row in 0...rows {
            let v = Float(row) / Float(rows)
            let elevation = .pi * (0.5 - v)
            for column in 0...slices {
                let u = Float(column) / Float(slices)
                let angle = (u - 0.5) * 2 * .pi
                // The foothills, peaks and open sky recede in successive layers.
                let height = max(0, sin(elevation))
                let foothill = exp(-pow((height - 0.039) / 0.034, 2))
                let ridge = exp(-pow((height - 0.112) / 0.062, 2))
                let distance = 86 - foothill * (42 + 6 * sin(3 * angle)) - 19 * ridge
                let radius = distance * cos(elevation)
                points.append([radius * sin(angle), eyeHeight + distance * sin(elevation), -radius * cos(angle)])
                let latitude = v < 0.5 ? v * horizon * 2 : horizon + (v - 0.5) * (1 - horizon) * 2
                uv.append([u, 1 - latitude])
            }
        }
        var mesh = MeshDescriptor(name: "Moonrise basin")
        mesh.positions = .init(points)
        mesh.textureCoordinates = .init(uv)
        mesh.primitives = .triangles(gridIndices(columns: slices, rows: rows))
        guard let resource = try? MeshResource.generate(from: [mesh]) else { return Entity() }
        let sky = ModelEntity(mesh: resource, materials: [material])
        sky.name = "Moon and mountain ridges"
        return sky
    }

    static func addLake(to water: Entity, material: UnlitMaterial) -> StillwaterWaveSurface? {
        let slices = 144
        let rings = 52
        var vertices = [WaterVertex]()
        for ring in 0...rings {
            let t = Float(ring) / Float(rings)
            let radius = 0.008 + 77 * pow(t, 2.25)
            let depression = atan2(eyeHeight - water.position.y, radius)
            let latitude = horizon + depression / (.pi / 2) * (1 - horizon)
            for slice in 0...slices {
                let u = Float(slice) / Float(slices)
                let angle = (u - 0.5) * 2 * .pi
                let point = SIMD3<Float>(sin(angle) * radius, 0, -cos(angle) * radius)
                vertices.append(WaterVertex(position: point, uv: [u, 1 - latitude]))
            }
        }
        let indices = gridIndices(columns: slices, rows: rings, reverse: true)
        // A deeper opaque layer supplies the blue-green bed below the koi. Reflections skim the
        // translucent upper layer, softening the fish as they pass beneath the waterline.
        var bed = MeshDescriptor(name: "Deep water")
        bed.positions = .init(vertices.map { vertex in
            // Keep the distant reflection registered with the sky. The basin drops
            // below the three-dimensional gravel and swimming fish in the near field.
            let radius = simd_length(vertex.position)
            let near = max(0, 1 - radius / 12)
            return vertex.position - [0, 0.24 + 0.84 * near * near, 0]
        })
        bed.textureCoordinates = .init(vertices.map(\.uv))
        bed.primitives = .triangles(indices)
        if let resource = try? MeshResource.generate(from: [bed]) {
            var deepWater = material
            deepWater.color.tint = UIColor(red: 0.74, green: 0.85, blue: 0.84, alpha: 1)
            water.addChild(ModelEntity(mesh: resource, materials: [deepWater]))
        }
        var reflection = material
        reflection.blending = .transparent(opacity: .init(floatLiteral: 0.36))
        if #available(visionOS 2, *),
           let animated = try? LakeReflections(vertices: vertices, indices: indices),
           let resource = try? MeshResource(from: animated.mesh) {
            water.addChild(ModelEntity(mesh: resource, materials: [reflection]))
            return animated
        }

        var mesh = MeshDescriptor(name: "Lake")
        mesh.positions = .init(vertices.map(\.position))
        mesh.textureCoordinates = .init(vertices.map(\.uv))
        mesh.primitives = .triangles(indices)
        if let resource = try? MeshResource.generate(from: [mesh]) {
            water.addChild(ModelEntity(mesh: resource, materials: [reflection]))
        }
        return nil
    }

    /// Lakebed elevation in world meters. The same undulating surface supports the
    /// gravel and receives the koi shadows, including as the fish leave a raised bar.
    static func bedHeight(x: Float, z: Float) -> Float {
        let channel = sin(1.3 * x + 0.64 * z) + 0.48 * sin(2.1 * z - 0.43 * x)
        return -0.34 + 0.051 * channel + 0.014 * sin(4.7 * x + 2.6 * z)
    }

    static func makeShoal() -> Entity {
        let shoal = Entity()
        shoal.name = "Submerged gravel bars"
        var bed = GardenMesh()
        bed.patch(columns: 64, rows: 44) { u, v in
            let x = (u - 0.5) * 7.6
            let z = -5.9 + v * 6.1
            return [x, bedHeight(x: x, z: z), z]
        }
        if let sandstone = sedimentTexture() {
            var silt = PhysicallyBasedMaterial()
            silt.baseColor = .init(tint: .white, texture: .init(sandstone))
            if #available(visionOS 2, *) { silt.writesDepth = false }
            else { silt.opacityThreshold = 0.008 }
            silt.roughness = 0.97
            silt.blending = .transparent(opacity: .init(floatLiteral: 1))
            bed.add(to: shoal, material: silt)
        }

        // Pebbles gather in the lee of larger stones. Group each mineral into one
        // draw instead of adding a model or per-frame update for every pebble.
        let bars: [(x: Float, z: Float, spread: Float)] = [
            (-2.24, -1.71, 0.78), (-1.47, -2.24, 0.55), (-1.01, -2.60, 0.43),
            (-0.65, -1.04, 0.64), (0.02, -1.12, 0.44), (0.43, -1.45, 0.32),
            (1.66, -2.76, 0.87), (1.19, -3.40, 0.57), (0.75, -3.85, 0.43)
        ]
        var seed: UInt32 = 0x41C653
        func random() -> Float {
            seed = 1_664_525 &* seed &+ 1_013_904_223
            return Float(seed >> 8) / 16_777_216
        }
        var stones = Array(repeating: GardenMesh(), count: 3)
        for (cluster, bar) in bars.enumerated() {
            let angle = cluster < 6 ? Float(-0.42) : 0.78
            for index in 0..<31 {
                let r = sqrt(random())
                let a = 2 * Float.pi * random()
                let along = bar.spread * r * cos(a)
                let across = 0.41 * bar.spread * r * sin(a)
                let x = bar.x + along * cos(angle) - across * sin(angle)
                let z = bar.z + along * sin(angle) + across * cos(angle)
                let radius = index == 0 ? 0.17 * bar.spread : 0.019 + 0.066 * pow(random(), 2)
                let size = GardenPoint(radius * (1 + 0.50 * random()), radius * (0.33 + 0.29 * random()), radius)
                let center = GardenPoint(x, bedHeight(x: x, z: z) + 0.12 * size.y, z)
                stones[Int(random() * 3)].stone(at: center, size: size, seed: a, columns: 9, rows: 5)
            }
        }
        for (mesh, tone) in zip(stones, [0x596964, 0x79837A, 0x435B58]) {
            mesh.add(to: shoal, material: GardenSculpture.material(tone, roughness: 0.74, grain: GardenSculpture.grain))
        }
        return shoal
    }

    /// Graded translucency lets the silt give way to the deep, reflective water
    /// without exposing the edge of a rectangular mesh.
    private static func sedimentTexture() -> TextureResource? {
        let width = 512, height = 384
        var rgba = [UInt8]()
        rgba.reserveCapacity(width * height * 4)
        var noise: UInt32 = 7301
        for row in 0..<height {
            let v = Float(row) / Float(height - 1)
            for column in 0..<width {
                let u = Float(column) / Float(width - 1)
                let x = (u - 0.5) * 2
                let z = (v - 0.5) * 2
                noise = noise &* 1_664_525 &+ 1_013_904_223
                let grain = Float(noise >> 24) / 255
                let eddy = cos(4.6 * x + 2.3 * z) + 0.5 * sin(8 * z - 2 * x)
                let edge = 1 - x * x - z * z - 0.15 * eddy
                let blend = min(1, max(0, 2.9 * edge))
                let band = sin(35 * z + 6 * sin(4 * x) + 2.3 * sin(9 * z + 2 * x))
                let tone = Int(13 * eddy + 9 * band + 34 * (grain - 0.5))
                let alpha = UInt8(210 * blend * blend * (3 - 2 * blend))
                // CGImage uses premultiplied RGBA for the translucent margins.
                for base in [86, 103, 95] {
                    rgba.append(UInt8(clamping: (base + tone) * Int(alpha) / 255))
                }
                rgba.append(alpha)
            }
        }
        guard let provider = CGDataProvider(data: Data(rgba) as CFData),
              let image = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                                  bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
        else { return nil }
        return try? TextureResource.generate(from: image, options: .init(semantic: .color))
    }

    static func rippleMesh() -> MeshResource {
        var points = [SIMD3<Float>]()
        var indices = [UInt32]()
        for radius: Float in [0.60, 0.83, 1] {
            let base = UInt32(points.count)
            for index in 0...108 {
                let angle = Float(index) / 108 * 2 * .pi
                let ray = SIMD3<Float>(cos(angle), 0, sin(angle))
                let edge = radius + 0.007 * sin(angle * 3 + radius * 4)
                let width = 0.003 + 0.007 * pow(cos(angle + 0.42), 2)
                points.append(ray * (edge - width))
                points.append(ray * (edge + width))
                if index < 108 {
                    let n = base + UInt32(index * 2)
                    indices += [n, n + 2, n + 1, n + 1, n + 2, n + 3]
                }
            }
        }
        var descriptor = MeshDescriptor(name: "Three wavefronts")
        descriptor.positions = .init(points)
        descriptor.primitives = .triangles(indices)
        return (try? MeshResource.generate(from: [descriptor])) ?? .generatePlane(width: 0.01, depth: 0.01)
    }

    private static func gridIndices(columns: Int, rows: Int, reverse: Bool = false) -> [UInt32] {
        var indices = [UInt32]()
        indices.reserveCapacity(rows * columns * 6)
        for row in 0..<rows {
            for column in 0..<columns {
                let a = UInt32(row * (columns + 1) + column)
                let b = a + UInt32(columns + 1)
                indices += reverse ? [a, a + 1, b, a + 1, b + 1, b] : [a, b, a + 1, a + 1, b, b + 1]
            }
        }
        return indices
    }
}

private struct WaterVertex {
    var position: SIMD3<Float>
    var uv: SIMD2<Float>
}

/// Two crossing swells deform the actual lake and bend its reflected moonlight. The buffer
/// and the three spatial harmonics are prepared once; each tick only mixes six coefficients.
@available(visionOS 2, *)
@MainActor
private final class LakeReflections: StillwaterWaveSurface {
    let mesh: LowLevelMesh
    private let vertices: [WaterVertex]
    private var harmonics = [(sine: SIMD3<Float>, cosine: SIMD3<Float>)]()

    init(vertices: [WaterVertex], indices: [UInt32]) throws {
        self.vertices = vertices
        let descriptor = LowLevelMesh.Descriptor(
            vertexCapacity: vertices.count,
            vertexAttributes: [
                .init(semantic: .position, format: .float3, offset: 0),
                .init(semantic: .uv0, format: .float2, offset: MemoryLayout<WaterVertex>.offset(of: \.uv)!)
            ],
            vertexLayouts: [.init(bufferIndex: 0, bufferStride: MemoryLayout<WaterVertex>.stride)],
            indexCapacity: indices.count
        )
        mesh = try LowLevelMesh(descriptor: descriptor)
        mesh.withUnsafeMutableIndices { destination in
            indices.withUnsafeBytes { destination.copyMemory(from: $0) }
        }
        mesh.parts.replaceAll([.init(indexCount: indices.count, bounds: .init(min: [-78, -0.04, -78], max: [78, 0.04, 78]))])
        harmonics = vertices.map { vertex in
            let x = vertex.position.x
            let z = vertex.position.z
            let a = 2.2 * x + 4.4 * z
            let b = -0.6 * x + 2.7 * z
            let c = 5.8 * x + 3.9 * z
            return ([sin(a), sin(b), sin(c)], [cos(a), cos(b), cos(c)])
        }
        update(time: 0)
    }

    func update(time: Float) {
        let a = time * 0.75, b = time * -0.56, c = time * 0.98
        let sine = SIMD3<Float>(sin(a), sin(b), sin(c))
        let cosine = SIMD3<Float>(cos(a), cos(b), cos(c))
        mesh.withUnsafeMutableBytes(bufferIndex: 0) { bytes in
            let buffer = bytes.bindMemory(to: WaterVertex.self)
            for index in vertices.indices {
                let wave = harmonics[index].sine * cosine + harmonics[index].cosine * sine
                var vertex = vertices[index]
                vertex.position.y = 0.006 * wave.x + 0.004 * wave.y
                vertex.uv.x += 0.002 * wave.y
                vertex.uv.y += 0.008 * wave.x + 0.004 * wave.z
                buffer[index] = vertex
            }
        }
    }
}
#endif
