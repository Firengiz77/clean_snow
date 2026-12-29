import SwiftUI

/// İlk gecədə hərəkəti göstərən barmaq. Toxunuşu tutmur, oyunçu altında oynayır.
struct TutorialView: View {
    let step: Tutorial.Step
    let isFirstPerson: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Barmağın yolu, nöqtə.
    private var travel: CGSize {
        switch step {
        case .push: CGSize(width: 0, height: -130)
        case .turn: CGSize(width: 110, height: 0)
        case .dump: CGSize(width: 100, height: -70)
        case .roof: CGSize(width: -110, height: -10)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            ZStack {
                Capsule()
                    .fill(.white.opacity(0.22))
                    .frame(width: hypot(travel.width, travel.height) + 34, height: 34)
                    .rotationEffect(.radians(atan2(travel.height, travel.width)))
                if reduceMotion {
                    finger.offset(x: travel.width / 2, y: travel.height / 2)
                } else {
                    TimelineView(.animation) { timeline in
                        let t = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.9) / 1.9
                        let move = min(max((t - 0.15) / 0.55, 0), 1), eased = move * move * (3 - 2 * move) - 0.5
                        finger
                            .offset(x: travel.width * eased, y: travel.height * eased)
                            .opacity(min(t / 0.12, (1 - t) / 0.2, 1))
                    }
                }
            }
            .frame(height: 190)
            .accessibilityHidden(true)
            Text(Tutorial.text(step, isFirstPerson: isFirstPerson))
                .font(.headline)
                .multilineTextAlignment(.center)
                .padding(14)
                .background(.ultraThinMaterial, in: .rect(cornerRadius: 16))
                .padding(.horizontal, 20)
                .accessibilityIdentifier("tutorial")
        }
        .padding(.bottom, 70)
        .allowsHitTesting(false)
        .id(step)
        .transition(.opacity)
    }

    private var finger: some View {
        Image(systemName: "hand.point.up.left.fill")
            .font(.system(size: 46))
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.6), radius: 5)
            // Barmağın ucu yolun üstündədir.
            .offset(x: 16, y: 20)
    }
}
