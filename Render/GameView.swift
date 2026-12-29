import RealityKit
import SwiftUI

struct GameView: UIViewRepresentable {
    let visualStep: Int

    func makeUIView(context: Context) -> StreetARView { StreetARView(layout: .first) }

    func updateUIView(_ view: StreetARView, context: Context) {
        view.street.apply(visualStep: visualStep)
    }
}

final class StreetARView: ARView {
    let street: StreetScene
    private(set) var rig: CameraRig

    init(layout: StreetLayout) {
        street = StreetScene(layout: layout)
        rig = CameraRig(aspect: 0.46, bounds: layout.bounds)
        super.init(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
        environment.background = .color(UIColor(red: 0.03, green: 0.05, blue: 0.11, alpha: 1))
        scene.addAnchor(street.root)
        accessibilityIdentifier = "street"
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }
    @available(*, unavailable) required init(frame: CGRect) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.height > 0 else { return }
        rig = CameraRig(aspect: Float(bounds.width / bounds.height), bounds: street.layout.bounds)
        street.apply(rig)
    }
}
