#if os(visionOS)
import RealityKit
import simd

/// Seven small landforms at different bearings give the nearer lake a moving silhouette
/// against the distant mountain panorama as the viewer turns or changes position.
@MainActor
enum StillwaterBanks {
    static func make() -> Entity {
        var banks = Shoreline()
        let outcrops = [
            Islet(x: -4.8, z: -6.8, width: 2.15, depth: 1.19, height: 0.60, seed: 2),
            Islet(x: 5.9, z: -9.8, width: 2.90, depth: 1.36, height: 0.70, seed: 6),
            Islet(x: -8.5, z: -12, width: 1.8, depth: 1.0, height: 0.36, seed: 9),
            Islet(x: -5.7, z: 2.8, width: 1.63, depth: 1.0, height: 0.42, seed: 11),
            Islet(x: 6.8, z: 2.3, width: 1.56, depth: 0.8, height: 0.33, seed: 4),
            Islet(x: -3.6, z: 8.4, width: 2.19, depth: 1.35, height: 0.50, seed: 8),
            Islet(x: 3.7, z: 10.3, width: 1.77, depth: 1.1, height: 0.42, seed: 12)
        ]
        for (index, islet) in outcrops.enumerated() {
            banks.addIslet(islet)
            switch index {
            case 0:
                banks.addPine(on: islet, dx: -0.15, dz: -0.06, height: 2.65, heading: -0.31)
                banks.addPine(on: islet, dx: -1.0, dz: 0.11, height: 1.44, heading: 2.6)
            case 1:
                banks.addPine(on: islet, dx: 0.06, dz: -0.10, height: 3.20, heading: 2.67)
                banks.addPine(on: islet, dx: 1.18, dz: 0.21, height: 1.83, heading: -1.32)
            case 3:
                banks.addPine(on: islet, dx: -0.2, dz: 0.02, height: 1.72, heading: -1.4)
            case 5:
                banks.addPine(on: islet, dx: -0.4, dz: -0.12, height: 2.3, heading: 1.4)
                banks.addPine(on: islet, dx: 0.54, dz: 0.1, height: 1.32, heading: -2.8)
            case 6:
                banks.addPine(on: islet, dx: 0.25, dz: 0.17, height: 1.58, heading: 2.2)
            default:
                break
            }
        }
        // Follow the left bank, leaving open water in front of the garden.
        let steps: [GardenPoint] = [
            [-1.08, 0.135, -0.58], [-1.62, 0.145, -1.11], [-2.09, 0.121, -1.57],
            [-2.42, 0.142, -2.19], [-2.74, 0.155, -2.88], [-2.95, 0.138, -3.61],
            [-3.15, 0.145, -4.28], [-3.36, 0.128, -5.03], [-3.64, 0.14, -5.71]
        ]
        for (index, center) in steps.enumerated() {
            let seed = Float(index) * 3.4
            banks.shingle.stone(at: center - [0, 0.05, 0], size: [0.27 + 0.045 * sin(seed), 0.11, 0.22], seed: seed)
        }
        return banks.entity()
    }
}

private struct Islet {
    let x, z, width, depth, height, seed: Float

    func edge(_ angle: Float, radius: Float) -> SIMD2<Float> {
        let coast = 1 + 0.10 * sin(3 * angle + seed) + 0.063 * cos(5 * angle + 0.7) + 0.033 * sin(7 * angle)
        return [x + cos(angle) * width * radius * coast, z + sin(angle) * depth * radius * coast]
    }
}

private struct Shoreline {
    private var ledge = GardenMesh()
    private var groundCover = GardenMesh()
    fileprivate var shingle = GardenMesh()
    private var bark = GardenMesh()
    private var needles = GardenMesh()
    private var hummocks = GardenMesh()
    private var rushes = GardenMesh()
    private var seedHeads = GardenMesh()

    mutating func addIslet(_ islet: Islet) {
        let slope: [(Float, Float)] = [(1.02, -0.20), (1, 0.06), (0.86, 0.40), (0.65, 0.54)]
        ledge.patch(columns: 54, rows: slope.count - 1) { u, v in
            let angle = u * 2 * .pi
            let ring = slope[Int((v * Float(slope.count - 1)).rounded())]
            let edge = islet.edge(angle, radius: ring.0)
            let uneven = 0.11 * sin(4 * angle + islet.seed) + 0.06 * cos(7 * angle)
            return [edge.x, 0.10 + islet.height * (ring.1 + uneven), edge.y]
        }
        groundCover.patch(columns: 54, rows: 10) { u, v in
            let angle = u * 2 * .pi
            let r = (1 - v) * 0.85
            let edge = islet.edge(angle, radius: max(0.0001, r))
            let knoll = 0.13 * sin(edge.x * 4 + islet.seed) + 0.06 * sin(edge.y * 5.3) + 0.03 * cos(edge.x * 9.1 + edge.y * 3)
            let hill = 0.48 + 0.43 * sin(v * .pi / 1.58) + knoll * sin(.pi * min(1, v * 3) / 2)
                + (0.11 * sin(4 * angle + islet.seed) + 0.06 * cos(7 * angle)) * r
            return [edge.x, 0.10 + islet.height * hill, edge.y]
        }
        for i in 0..<37 {
            let angle = Float(i) * 2.39996 + islet.seed
            // Cliffs break into groups of shingle at alternating coves.
            let cove = sin(2 * angle + islet.seed * 0.7)
            let coast = islet.edge(angle, radius: 0.88 + 0.13 * cos(3 * angle))
            let size = islet.width * (0.022 + 0.115 * max(0, cove) + 0.046 * abs(cos(1.44 * angle)))
            shingle.stone(at: [coast.x, 0.105, coast.y], size: [size * 1.2, size * 0.70, size], seed: angle, columns: 11, rows: 6)
            let r = 0.19 + 0.62 * abs(sin(3.71 * angle))
            let hill = islet.edge(angle, radius: r)
            let crest = islet.height * (0.48 + 0.40 * sin((1 - r / 0.85) * .pi / 1.58))
            let mound = 0.08 + 0.15 * abs(sin(angle))
            hummocks.stone(at: [hill.x, crest + 0.085, hill.y], size: [mound * 1.3, mound * 0.51, mound], seed: angle, columns: 9, rows: 5)
        }
        // Sedge crowns emerge just above the waterline, particularly around the lee shore.
        for i in 0..<25 {
            let angle = Float(i) * 2.39996 + islet.seed
            let edge = islet.edge(angle, radius: 0.99 + 0.11 * sin(angle * 3))
            addSedge(at: [edge.x, 0.075, edge.y], seed: angle)
        }
    }

    private mutating func addSedge(at center: GardenPoint, seed: Float) {
        for blade in 0..<15 {
            let angle = Float(blade) * 2.39996 + seed
            let direction = GardenPoint(cos(angle), 0, sin(angle))
            let side = GardenPoint(-direction.z, 0, direction.x)
            let spread = 0.05 + 0.12 * abs(sin(3 * angle))
            let height = 0.23 + 0.22 * abs(cos(angle * 5))
            let start = center + direction * (0.025 + 0.022 * sin(angle * 4))
            rushes.patch(columns: 2, rows: 4) { u, v in
                let tip = start + direction * (spread * v * v)
                let fold = direction * (0.007 * (1 - abs(u * 2 - 1)) * (1 - v))
                return tip + side * ((u - 0.5) * 0.025 * (1 - v * v)) + fold + [0, height * v - 0.04 * v * v, 0]
            }
            if blade.isMultiple(of: 6) {
                let top = start + direction * 0.048 + [0, height * 1.13, 0]
                rushes.tube(points: [start, top], radii: [0.0056, 0.0032], sides: 5)
                seedHeads.stone(at: top, size: [0.008, 0.035, 0.008], seed: angle, columns: 6, rows: 4)
            }
        }
    }

    mutating func addPine(on islet: Islet, dx: Float, dz: Float, height: Float, heading: Float) {
        let base = GardenPoint(islet.x + dx, islet.height * 0.74 + 0.10, islet.z + dz)
        let breeze = GardenPoint(cos(heading), 0, sin(heading))
        let crosswind = GardenPoint(-breeze.z, 0, breeze.x)
        func trunk(at fraction: Float) -> GardenPoint {
            let bow = (0.29 * fraction * fraction - 0.084 * sin(2 * .pi * fraction)) * height
            return base + breeze * bow + crosswind * (height * 0.04 * sin(.pi * fraction)) + [0, height * fraction, 0]
        }
        let divisions = 12
        let spine = (0...divisions).map { trunk(at: Float($0) / Float(divisions)) }
        let girth = (0...divisions).map { height * (0.004 + 0.052 * pow(1 - Float($0) / Float(divisions), 1.17)) }
        bark.tube(points: spine, radii: girth, sides: 9)
        // Roots flare into the ground; young twigs split irregularly off the older,
        // weather-bent limbs. Their terminal sprays grow in three dimensions.
        for root in 0..<5 {
            let a = Float(root) * 2.39996 + islet.seed
            let offset = GardenPoint(cos(a), 0, sin(a)) * (height * 0.085)
            bark.tube(points: [trunk(at: 0.12), base + offset * 0.67, base + offset * 1.6 - [0, height * 0.047, 0]],
                      radii: [0.027 * height, 0.019 * height, 0.005 * height], sides: 6)
        }
        let branchBands: [Float] = [0.28, 0.31, 0.38, 0.46, 0.52, 0.53, 0.61, 0.67, 0.73, 0.77, 0.84, 0.90, 0.96]
        for (bough, fraction) in branchBands.enumerated() {
            let angle = Float(bough) * 2.39996 + islet.seed
            let direction = breeze * cos(angle) + crosswind * sin(angle)
            let side = GardenPoint(-direction.z, 0, direction.x)
            let reach = height * (0.11 + 0.35 * (1 - fraction)) * (1.03 + 0.20 * cos(angle))
            let fork = trunk(at: fraction)
            let elbow = fork + direction * (reach * 0.42) + side * (0.10 * reach * sin(angle)) - [0, height * 0.042, 0]
            let bend = elbow + direction * (reach * 0.37) + side * (0.11 * reach) + [0, reach * 0.13, 0]
            let tip = bend + direction * (reach * 0.30) + [0, height * (0.06 + 0.05 * sin(angle)), 0]
            bark.tube(points: [fork, elbow, bend, tip], radii: [height * 0.018, height * 0.011, height * 0.007, height * 0.002], sides: 7)
            let length = height * (0.20 + 0.07 * sin(angle * 1.6)) * (1 - fraction * 0.29)
            for twig in 0..<7 {
                let k = Float(twig)
                let sign: Float = twig.isMultiple(of: 2) ? -1 : 1
                let t = 0.13 + 0.12 * k
                let start = elbow + (tip - elbow) * t
                let splay = side * (sign * (0.43 + 0.48 * abs(sin(angle + k))))
                let lift = GardenPoint(0, 0.26 + 0.38 * sin(k * 2.7 + angle), 0)
                let shoot = simd_normalize(direction * 0.74 + splay + lift)
                let extent = length * (0.62 + 0.31 * cos(1.47 * k + angle))
                let end = start + shoot * extent
                let joint = start + shoot * (extent * 0.48) - [0, 0.04 * extent, 0]
                bark.tube(points: [start, joint, end], radii: [height * 0.005, height * 0.003, height * 0.001], sides: 5)
                for sprig in 0..<5 {
                    let n = Float(sprig)
                    let base = joint + (end - joint) * (0.18 + n * 0.15)
                    let fan = simd_normalize(shoot + side * ((n - 2) * 0.54) + [0, 0.1 + 0.53 * sin(k + n + angle), 0])
                    let size = length * (0.68 + 0.21 * cos(2 * n + k))
                    needles.frond(from: base, to: base + fan * size, width: size * 0.69,
                                  roll: n * 0.89 + 0.55 * sin(k + angle))
                }
            }
        }
    }

    @MainActor func entity() -> Entity {
        let root = Entity()
        let texture = GardenSculpture.grain
        ledge.add(to: root, material: GardenSculpture.material(0x83918B, roughness: 0.88, grain: texture))
        groundCover.add(to: root, material: GardenSculpture.material(0x768375, roughness: 0.94, grain: texture))
        hummocks.add(to: root, material: GardenSculpture.material(0x82937C, roughness: 0.96, grain: texture))
        shingle.add(to: root, material: GardenSculpture.material(0x8B9792, roughness: 0.74, grain: texture))
        bark.add(to: root, material: GardenSculpture.material(0x857462, roughness: 0.95, grain: texture))
        needles.add(to: root, material: PineNeedles.material)
        rushes.add(to: root, material: GardenSculpture.material(0x879680, roughness: 0.89))
        seedHeads.add(to: root, material: GardenSculpture.material(0xA69C7B, roughness: 0.96))
        return root
    }
}
#endif
