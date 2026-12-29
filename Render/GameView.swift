import Combine
import RealityKit
import SwiftUI

struct GameView: UIViewRepresentable {
    let settings: AppSettings
    let isActive: Bool

    func makeUIView(context: Context) -> StreetARView { StreetARView(layout: .first) }

    func updateUIView(_ view: StreetARView, context: Context) {
        view.street.apply(visualStep: settings.visualStep)
        view.setFeedback(sound: settings.isSoundOn, haptics: settings.isHapticsOn, isActive: isActive)
    }
}

final class StreetARView: ARView {
    let street: StreetScene
    private(set) var rig: CameraRig
    private var world: SnowWorld
    private let snowMap: SnowColorMap?
    private let sound = SoundEngine()
    private let haptics = HapticEngine()
    private var updates: (any Cancellable)?
    private var touch: UITouch?

    init(layout: StreetLayout) {
        street = StreetScene(layout: layout)
        rig = CameraRig(aspect: 0.46, bounds: layout.bounds)
        world = SnowWorld(layout: layout)
        snowMap = SnowColorMap(grid: world.grid, layout: layout)
        super.init(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
        environment.background = .color(UIColor(red: 0.03, green: 0.05, blue: 0.11, alpha: 1))
        scene.addAnchor(street.root)
        accessibilityIdentifier = "street"
        if let snowMap { street.showSnow(snowMap) }
        updates = scene.subscribe(to: SceneEvents.Update.self) { [weak self] event in
            self?.tick(Float(event.deltaTime))
        }
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }
    @available(*, unavailable) required init(frame: CGRect) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.height > 0 else { return }
        rig = CameraRig(aspect: Float(bounds.width / bounds.height), bounds: street.layout.bounds)
        street.apply(rig)
    }

    func setFeedback(sound isSoundOn: Bool, haptics isHapticsOn: Bool, isActive: Bool) {
        sound.setEnabled(isSoundOn && isActive)
        haptics.setEnabled(isHapticsOn && isActive)
        if isActive {
            sound.resume()
            haptics.resume()
        }
    }

    private func tick(_ dt: Float) {
        world.update(dt: dt)
        let feel = ShovelFeel(world.shovel.contact)
        sound.update(feel)
        haptics.update(feel, dt: dt)
        snowMap?.update(from: world.grid)
        street.moveShovel(to: world.shovel.position, heading: world.shovel.heading, isDown: world.shovel.isDown)
    }

    // MARK: Toxunuş

    private func ground(under touch: UITouch) -> SIMD2<Float>? {
        let p = touch.location(in: self)
        return rig.ground(atNDC: [Float(p.x / bounds.width) * 2 - 1, 1 - Float(p.y / bounds.height) * 2])
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard touch == nil, let first = touches.first, let p = ground(under: first) else { return }
        touch = first
        world.touchDown(at: p)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch, touches.contains(touch), let p = ground(under: touch) else { return }
        // Barmaq maşının üstündən başlayıbsa, boş yerə çatanda kürək yerə qoyulur.
        if world.shovel.isDown { world.target = p } else { world.touchDown(at: p) }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch, touches.contains(touch) else { return }
        self.touch = nil
        world.touchUp()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { touchesEnded(touches, with: event) }
}
