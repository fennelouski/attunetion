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
        bed.positions = .init(vertices.map { $0.position - [0, 0.24, 0] })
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
