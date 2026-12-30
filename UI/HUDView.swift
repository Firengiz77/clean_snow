import SwiftUI

struct HUDView: View {
    let session: GameSession
    let campaign: Campaign
    let meter: PerformanceMeter
    @Binding var toolButton: CGRect?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let openSettings: () -> Void
    let openDebug: () -> Void

    var body: some View {
        VStack {
            HStack(spacing: 14) {
                Text(session.clockText).accessibilityLabel("Saat \(session.clockText)").accessibilityIdentifier("clock")
                Spacer()
                Text("\(session.percent)%").accessibilityLabel("Təmizlənib: \(session.percent)%").accessibilityIdentifier("percent")
                ChimeButton(action: openSettings) { Image(systemName: "pause.fill").frame(width: 40, height: 40) }
                    .accessibilityLabel("Fasilə və ayarlar")
                #if DEBUG
                // `-clean YES`: mağaza şəkillərində sazlama düyməsi görünmür.
                if !UserDefaults.standard.bool(forKey: "clean") {
                    Button(action: openDebug) { Image(systemName: "ladybug").frame(width: 40, height: 40) }
                        .accessibilityLabel("Sazlama")
                }
                #endif
            }
            .font(.title2.bold().monospacedDigit())
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
            .background(.black.opacity(0.55), in: .capsule)
            .padding(.horizontal, 12)
            // Uzun yazı saatla düymələrin üst-üstə düşməsinə səbəb olmasın.
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            if meter.isOn { MeterView(log: meter.log, quality: meter.quality) }
            Spacer()
            if let item = session.pendingItem {
                ItemCard(item: item) { session.decide(item, sell: $0) }
            } else if session.phase == .morning {
                hint("Səhər açılır, adamlar yola çıxır")
            } else if session.showsHint, session.tutorial == nil {
                hint(session.plan.news)
            }
            // Ən aşağıdadır ki, ipucu və ya kart çıxanda düymələr barmağın altından sürüşməsin.
            if session.phase == .playing {
                HStack(alignment: .bottom) {
                    toolBadge
                    Spacer(minLength: 8)
                    if session.isFirstPerson { raiseButton }
                }
                .padding(.horizontal, 14)
            }
        }
        .padding(.bottom, 8)
        .overlay {
            if let step = session.tutorial?.step, session.pendingItem == nil, session.phase == .playing, !session.isChoosingTool {
                TutorialView(step: step, isFirstPerson: session.isFirstPerson)
            }
        }
        .overlay { if session.isChoosingTool { ToolPicker(session: session, campaign: campaign) } }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: session.tutorial?.step)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: session.isChoosingTool)
        .onChange(of: session.pendingItem?.kind) { _, kind in
            if let kind { AccessibilityNotification.Announcement("Tapıldı: \(kind.name)").post() }
        }
        .onChange(of: session.tutorial?.step, initial: true) { _, step in
            if let step { AccessibilityNotification.Announcement(Tutorial.text(step, isFirstPerson: session.isFirstPerson)).post() }
        }
    }

    private var raiseButton: some View {
        Button { session.isShovelRaised.toggle() } label: {
            Label(session.isShovelRaised ? session.tool.lowerLabel : session.tool.raiseLabel,
                  systemImage: session.isShovelRaised ? "arrow.down" : "arrow.up")
        }
        .buttonStyle(.borderedProminent)
        .tint(.black.opacity(0.55))
    }

    /// Toxunuşu `StreetARView` tutur (`toolButton`), burada yalnız görüntü və VoiceOver var.
    private var toolBadge: some View {
        Image(systemName: session.tool.symbol)
            .font(.title2)
            .frame(width: 56, height: 56)
            .background(.black.opacity(0.55), in: .circle)
            .overlay { Circle().stroke(.white.opacity(0.35), lineWidth: 1) }
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { toolButton = $0 }
            .onDisappear { toolButton = nil }
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel("Alət: \(session.tool.name)")
            .accessibilityHint("Aləti dəyişir")
            .accessibilityIdentifier("tool")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { session.chooseTool() }
            .accessibilityHidden(session.isChoosingTool)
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

/// Gecənin ortasında açılan alət siyahısı. Kənara toxunanda bağlanır.
private struct ToolPicker: View {
    let session: GameSession
    let campaign: Campaign

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.35)
                .ignoresSafeArea()
                .contentShape(.rect)
                .onTapGesture(perform: session.stopChoosing)
                .accessibilityHidden(true)
            VStack(spacing: 12) {
                HStack {
                    Text("Alət seç").font(.headline).accessibilityAddTraits(.isHeader)
                    Spacer()
                    ChimeButton(action: session.stopChoosing) { Image(systemName: "xmark").frame(width: 44, height: 44) }
                        .accessibilityLabel("Siyahını bağla")
                }
                ToolRow(progress: campaign.progress, current: session.tool) { tool in
                    if campaign.swap(to: tool, in: session) { session.stopChoosing() }
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 4)
            .padding(.bottom, 14)
            .background(.regularMaterial, in: .rect(cornerRadius: 20))
            .padding(.horizontal, 12)
            .padding(.bottom, 8)
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, session.stopChoosing)
        .transition(.opacity)
    }
}

/// Ölçü rejimində rəqəmlər.
private struct MeterView: View {
    let log: PerformanceLog
    let quality: GraphicsQuality

    var body: some View {
        Text("\(Int(log.recentFPS.rounded())) FPS · 1%: \(Int(log.lowFPS)) · \(Int(log.memory)) MB · \(PerformanceLog.heatName(log.heat)) · Q\(quality.rawValue)")
            .font(.caption.monospacedDigit())
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(.black.opacity(0.6), in: .capsule)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

private struct ItemCard: View {
    let item: LostItem
    let decide: (_ sell: Bool) -> Void

    var body: some View {
        VStack(spacing: 10) {
            Label("Tapıldı: \(item.kind.name)", systemImage: item.kind.symbol).font(.headline).accessibilityAddTraits(.isHeader)
            HStack {
                ChimeButton { decide(false) } label: { Text("Qaytar (+\(item.kind.respect) hörmət)").frame(maxWidth: .infinity) }
                    .buttonStyle(.borderedProminent)
                ChimeButton { decide(true) } label: { Text("Sat (+\(item.kind.price) ₼)").frame(maxWidth: .infinity) }
                    .buttonStyle(.bordered)
            }
            .font(.subheadline)
        }
        .padding(14)
        .background(.ultraThinMaterial, in: .rect(cornerRadius: 18))
        .padding(.horizontal, 12)
    }
}
