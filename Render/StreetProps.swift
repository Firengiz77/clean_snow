import RealityKit
import simd

/// VISUAL_STEP 3: hər qəlib bir mesh-dir, bütün surətləri instancing ilə bir dəfəyə çəkilir.
@MainActor
enum StreetProps {
    static func build(_ placements: [PropPlacement]) -> Entity {
        let root = Entity()
        for kind in PropKind.allCases {
            for template in 0..<kind.templates {
                let copies = placements.filter { $0.kind == kind && $0.template == template }
                if !copies.isEmpty, let e = instanced(ModelLibrary.prop(kind, template), copies.map(\.matrix)) { root.addChild(e) }
            }
        }
        return root
    }

    static func instanced(_ name: String, _ matrices: [simd_float4x4]) -> ModelEntity? {
        guard let loaded = ModelLibrary.clone(file: name), let source = firstModel(in: loaded), let model = source.model else { return nil }
        // USDZ-nin öz dönməsi (z yuxarı -> y yuxarı) hər surətə daxil edilir.
        let local = source.transformMatrix(relativeTo: loaded.parent)
        let original = model.mesh.contents
        var contents = MeshResource.Contents()
        contents.models = original.models
        var instances: [MeshResource.Instance] = []
        for (i, matrix) in matrices.enumerated() {
            for part in original.instances {
                instances.append(MeshResource.Instance(id: "\(i)-\(part.id)", model: part.model, at: matrix * local * part.transform))
            }
        }
        contents.instances = MeshInstanceCollection(instances)
        guard let mesh = try? MeshResource.generate(from: contents) else { return nil }
        let all = ModelEntity(mesh: mesh, materials: model.materials)
        if let shade = loaded.components[BakedShade.self] { all.components.set(shade) }
        return all
    }

    private static func firstModel(in e: Entity) -> ModelEntity? {
        if let m = e as? ModelEntity, m.model != nil { return m }
        return e.children.lazy.compactMap(firstModel).first
    }
}
