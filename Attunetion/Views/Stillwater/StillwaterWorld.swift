// A meter-scaled lake. The water, nearby banks, garden and distant terrain occupy different depths.
#if os(visionOS)
import RealityKit
import SwiftUI
import UIKit

struct StillwaterSurface: Component {}

@MainActor
enum StillwaterWorld {
    static let name = "stillwater-world"
    private static let registration: Void = {
        LakeLife.registerComponent()
        StillwaterSurface.registerComponent()
        LakeMotion.registerSystem()
    }()

    static func registerSystems() { _ = registration }

    static func make() async -> Entity {
        let world = Entity()
        world.name = name
        let water = Entity()
        water.name = "Lake surface"
        water.position.y = StillwaterWatershed.waterLevel
        var surface = UnlitMaterial(color: UIColor(red: 0.086, green: 0.20, blue: 0.21, alpha: 1))
        // The landscape is a vision-idiom image inside Assets.car. Resolve the correct
        // rendition through the catalog before creating its color texture.
        if let image = UIImage(named: "StillwaterHorizon")?.cgImage {
            let texture: TextureResource?
            if #available(visionOS 2, *) {
                texture = try? await TextureResource(image: image, options: .init(semantic: .color))
            } else {
                texture = try? TextureResource.generate(from: image, options: .init(semantic: .color))
            }
            if let texture { surface.color = .init(tint: .white, texture: .init(texture)) }
        }
        let dome = StillwaterWatershed.sky(material: surface)
        world.addChild(dome)
        let waterMesh = StillwaterWatershed.addLake(to: water, material: surface)
        water.components.set(StillwaterSurface())
        water.components.set(InputTargetComponent())
        water.components.set(CollisionComponent(shapes: [.generateBox(size: [36, 0.02, 36])], isStatic: true))
        world.addChild(water)

        let lanterns = StillwaterLanterns()
        world.addChild(lanterns.root)
        world.addChild(StillwaterWatershed.makeShoal())
        let school = StillwaterKoi.make()
        world.addChild(school)
        world.addChild(StillwaterBanks.make())
        let lights = makeFireflies()
        world.addChild(lights)

        if #available(visionOS 2, *) {
            let moonlight = DirectionalLight()
            moonlight.light.color = UIColor(red: 0.91, green: 0.87, blue: 0.76, alpha: 1)
            moonlight.light.intensity = 2200
            moonlight.look(at: [0, 0, -2], from: [6, 9, -7], relativeTo: nil)
            world.addChild(moonlight)

            let skylight = DirectionalLight()
            skylight.light.color = UIColor(red: 0.79, green: 0.90, blue: 1, alpha: 1)
            skylight.light.intensity = 2200
            skylight.look(at: [0, 0.4, -2], from: [-3, 5, 3], relativeTo: nil)
            world.addChild(skylight)
        }
        world.components.set(LakeLife(school: school, fireflies: lights, waves: waterMesh, lanterns: lanterns))
        return world
    }

    static func setMotion(in world: Entity, enabled: Bool) {
        world.components[LakeLife.self]?.moving = enabled
    }

    static func releaseLantern(in world: Entity, minute: Int) {
        guard let life = world.components[LakeLife.self] else { return }
        life.lanterns.release(minute: minute, time: life.time, moving: life.moving)
    }

    static func touch(_ water: Entity, at point: SIMD3<Float>) {
        guard let life = water.parent?.components[LakeLife.self] else { return }
        // These recycle even when someone taps quickly. Under Reduce Motion a still ring acknowledges the tap.
        if life.ripples.count == 6 {
            life.ripples.removeFirst().entity.removeFromParent()
        }
        let ring = ModelEntity(mesh: life.rippleMesh, materials: [life.rippleMaterial])
        ring.position = [point.x, 0.025, point.z]
        ring.scale = SIMD3(repeating: life.moving ? 0.08 : 0.42)
        water.addChild(ring)
        life.ripples.append(.init(entity: ring))
    }

    private static func makeFireflies() -> Entity {
        let group = Entity()
        let mesh = MeshResource.generateSphere(radius: 0.004)
        let light = UnlitMaterial(color: UIColor(red: 1, green: 0.89, blue: 0.55, alpha: 1))
        for i in 0..<20 {
            let index = Float(i)
            let angle = index * 2.39996
            let radius: Float = 2.4 + 0.32 * Float(i % 8)
            let spark = ModelEntity(mesh: mesh, materials: [light])
            spark.position = [radius * sin(angle), 0.37 + 0.64 * abs(sin(index * 1.82)), radius * cos(angle)]
            group.addChild(spark)
        }
        return group
    }
}

@MainActor
private final class LakeLife: Component {
    struct Ripple {
        let entity: Entity
        var age: Float = 0
    }
    let school: Entity
    let fireflies: Entity
    let restingPositions: [SIMD3<Float>]
    let lanterns: StillwaterLanterns
    let waves: StillwaterWaveSurface?
    var moving = true
    var time: Float = 0
    var lastWaterUpdate: Float = -1
    var ripples = [Ripple]()
    let rippleMesh: MeshResource
    let rippleMaterial: UnlitMaterial

    init(school: Entity, fireflies: Entity, waves: StillwaterWaveSurface?, lanterns: StillwaterLanterns) {
        self.school = school
        self.fireflies = fireflies
        self.restingPositions = fireflies.children.map(\.position)
        self.lanterns = lanterns
        self.waves = waves
        rippleMesh = StillwaterWatershed.rippleMesh()
        var material = UnlitMaterial(color: .init(red: 0.73, green: 0.87, blue: 0.83, alpha: 1))
        material.blending = .transparent(opacity: .init(floatLiteral: 0.48))
        rippleMaterial = material
    }
}

private struct LakeMotion: System {
    static let query = EntityQuery(where: .has(LakeLife.self))
    init(scene: RealityKit.Scene) {}

    func update(context: SceneUpdateContext) {
        for world in context.entities(matching: Self.query, updatingSystemWhen: .rendering) {
            guard let life = world.components[LakeLife.self] else { continue }
            let delta = Float(min(0.1, context.deltaTime))
            updateRipples(life, delta: delta)
            guard life.moving else { continue }
            life.time += delta
            let time = life.time
            StillwaterKoi.update(life.school, time: time)
            life.lanterns.update(time: time, moving: true)
            for (index, light) in life.fireflies.children.enumerated() {
                let beat = Float(index) * 2.39 + time * 0.42
                let drift = SIMD3<Float>(0.15 * sin(beat), 0.085 * cos(beat * 1.2), 0.13 * sin(0.73 * beat))
                light.position = life.restingPositions[index] + drift
                light.scale = SIMD3(repeating: 0.7 + 0.42 * sin(0.68 * beat))
            }
            if time - life.lastWaterUpdate >= 1.0 / 24 {
                life.waves?.update(time: time)
                life.lastWaterUpdate = time
            }
        }
    }

    private func updateRipples(_ life: LakeLife, delta: Float) {
        for index in life.ripples.indices.reversed() {
            life.ripples[index].age += delta
            let ripple = life.ripples[index]
            let progress = min(ripple.age / (life.moving ? 3.2 : 1.2), 1)
            if progress == 1 {
                ripple.entity.removeFromParent()
                life.ripples.remove(at: index)
            } else {
                if life.moving { ripple.entity.scale = SIMD3(repeating: 0.08 + 0.82 * progress) }
                ripple.entity.components.set(OpacityComponent(opacity: (1 - progress) * (1 - progress)))
            }
        }
    }
}
#endif
