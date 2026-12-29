import Combine
import RealityKit
import SwiftUI

struct GameView: UIViewRepresentable {
    let session: GameSession
    let settings: AppSettings
    let isActive: Bool

    func makeUIView(context: Context) -> StreetARView { StreetARView(game: session) }

    func updateUIView(_ view: StreetARView, context: Context) {
        view.street.apply(visualStep: settings.visualStep)
        view.setFeedback(sound: settings.isSoundOn, haptics: settings.isHapticsOn, isActive: isActive)
    }
}

final class StreetARView: ARView {
    let street: StreetScene
    private(set) var rig: CameraRig
    private let game: GameSession
    private let actors = NightActors()
    private let snowMap: SnowColorMap?
    private let sound = SoundEngine()
    private let haptics = HapticEngine()
    private var updates: (any Cancellable)?
    private var touch: UITouch?

    init(game: GameSession) {
        self.game = game
        let layout = game.layout
        street = StreetScene(layout: layout)
        rig = CameraRig(aspect: 0.46, bounds: layout.bounds)
        snowMap = SnowColorMap(grid: game.world.grid, layout: layout)
        super.init(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
        environment.background = .color(UIColor(red: 0.03, green: 0.05, blue: 0.11, alpha: 1))
        scene.addAnchor(street.root)
        street.root.addChild(actors.root)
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
        game.update(dt: dt)
        let shovel = game.world.shovel
        let isPlaying = game.phase == .playing && !game.isPaused
        let feel = isPlaying ? ShovelFeel(shovel.contact) : ShovelFeel()
        sound.update(feel)
        haptics.update(feel, dt: dt)
        if game.didRoofLand {
            sound.thud()
            haptics.tap(intensity: 0.9, sharpness: 0.1)
        }
        snowMap?.update(from: game.world.grid)
        street.moveShovel(to: shovel.position, heading: shovel.heading, isDown: shovel.isDown)
        actors.update(from: game)
    }

    // MARK: Toxunuş

    private func points(under touch: UITouch) -> (ground: SIMD2<Float>, roof: SIMD2<Float>)? {
        let p = touch.location(in: self)
        let ndc = SIMD2<Float>(Float(p.x / bounds.width) * 2 - 1, 1 - Float(p.y / bounds.height) * 2)
        guard let ground = rig.ground(atNDC: ndc), let roof = rig.ground(atNDC: ndc, height: StreetLayout.carHeight) else { return nil }
        return (ground, roof)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard touch == nil, let first = touches.first, let p = points(under: first) else { return }
        touch = first
        game.touchBegan(ground: p.ground, roof: p.roof)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch, touches.contains(touch), let p = points(under: touch) else { return }
        game.touchMoved(ground: p.ground, roof: p.roof)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch, touches.contains(touch) else { return }
        self.touch = nil
        game.touchEnded()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { touchesEnded(touches, with: event) }
}
