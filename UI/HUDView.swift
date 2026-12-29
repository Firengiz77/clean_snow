import SwiftUI

struct HUDView: View {
    let session: GameSession
    let openSettings: () -> Void
    let openDebug: () -> Void

    var body: some View {
        VStack {
            HStack(spacing: 14) {
                Text(session.clockText).accessibilityIdentifier("clock")
                Spacer()
                Text("\(session.percent)%").accessibilityIdentifier("percent")
                Button(action: openSettings) { Image(systemName: "pause.fill").frame(width: 40, height: 40) }
                    .accessibilityLabel("Fasilə və ayarlar")
                #if DEBUG
                Button(action: openDebug) { Image(systemName: "ladybug").frame(width: 40, height: 40) }
                    .accessibilityLabel("Sazlama")
                #endif
            }
            .font(.title2.bold().monospacedDigit())
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
            .background(.black.opacity(0.55), in: .capsule)
            .padding(.horizontal, 12)
            Spacer()
            if session.isFirstPerson, session.phase == .playing {
                Button { session.isShovelRaised.toggle() } label: {
                    Label(session.isShovelRaised ? session.tool.lowerLabel : session.tool.raiseLabel,
                          systemImage: session.isShovelRaised ? "arrow.down" : "arrow.up")
                }
                .buttonStyle(.borderedProminent)
                .tint(.black.opacity(0.55))
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.horizontal, 14)
            }
            if let item = session.pendingItem {
                ItemCard(item: item) { session.decide(item, sell: $0) }
            } else if session.phase == .morning {
                hint("Səhər açılır, adamlar yola çıxır")
            } else if session.showsHint, session.tutorial == nil {
                hint(session.plan.news)
            }
        }
        .padding(.bottom, 8)
        .overlay {
            if let step = session.tutorial?.step, session.pendingItem == nil, session.phase == .playing {
                TutorialView(step: step, isFirstPerson: session.isFirstPerson)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: session.tutorial?.step)
    }

    private func hint(_ text: String) -> some View {
        Text(text)
            .font(.callout)
            .multilineTextAlignment(.center)
            .padding(14)
            .background(.ultraThinMaterial, in: .rect(cornerRadius: 16))
            .padding(.horizontal, 20)
            .allowsHitTesting(false)
    }
}

private struct ItemCard: View {
    let item: LostItem
    let decide: (_ sell: Bool) -> Void

    var body: some View {
        VStack(spacing: 10) {
            Label("Tapıldı: \(item.kind.name)", systemImage: item.kind.symbol).font(.headline)
            HStack {
                Button { decide(false) } label: { Text("Qaytar (+\(item.kind.respect) hörmət)").frame(maxWidth: .infinity) }
                    .buttonStyle(.borderedProminent)
                Button { decide(true) } label: { Text("Sat (+\(item.kind.price) ₼)").frame(maxWidth: .infinity) }
                    .buttonStyle(.bordered)
            }
            .font(.subheadline)
        }
        .padding(14)
        .background(.ultraThinMaterial, in: .rect(cornerRadius: 18))
        .padding(.horizontal, 12)
    }
}
