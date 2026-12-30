import SwiftUI

struct ResultView: View {
    let plan: NightPlan
    let result: NightResult
    /// Növbəti gecə açıqdırsa ona keçid, bağlıdırsa səbəbi.
    let next: (gate: Progress.Gate, go: () -> Void)?
    let again: () -> Void
    let menu: () -> Void

    var body: some View {
        FittingScroll {
            VStack(spacing: 14) {
                Text("Səhər açıldı").font(.title.bold()).accessibilityAddTraits(.isHeader)
                HStack {
                    ForEach(0..<3, id: \.self) { i in
                        Image(systemName: i < result.stars ? "star.fill" : "star")
                    }
                }
                .font(.largeTitle)
                .foregroundStyle(.yellow)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(result.stars) ulduz")
                VStack(spacing: 8) {
                    LabeledContent("Təmizlənib", value: "\(result.percent)%")
                    LabeledContent("Pul", value: "+\(result.money) ₼")
                    LabeledContent("Hörmət", value: "+\(result.respect)")
                }
                Text(result.someoneSlipped ? "Qarlı yerdə biri sürüşdü." : "Hamı təmiz yolla rahat keçdi.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                if result.stars > 0, !plan.story.text.isEmpty {
                    PageView(number: plan.number, page: plan.story)
                } else if result.stars == 0 {
                    Text("Hekayənin davamı üçün ən azı bir ulduz lazımdır.").foregroundStyle(.orange).multilineTextAlignment(.center)
                }
                buttons
            }
            .padding(22)
            .background(.ultraThinMaterial, in: .rect(cornerRadius: 24))
            .padding(18)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black.opacity(0.45))
    }

    @ViewBuilder private var buttons: some View {
        if let next {
            switch next.gate {
            case .open:
                ChimeButton(action: next.go) { Text("Növbəti gecə").frame(maxWidth: .infinity) }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
            case .needsRespect(let amount):
                Label("Növbəti küçə \(amount) hörmətlə açılır", systemImage: "lock.fill").foregroundStyle(.orange)
            case .needsNight: EmptyView()
            }
        }
        HStack {
            ChimeButton(action: again) { Text("Yenidən").lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: .infinity) }
            ChimeButton(action: menu) { Text("Menyu").lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: .infinity) }
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
    }
}

/// Hekayənin bir səhifəsi, yanında ayaq izləri.
struct PageView: View {
    let number: Int
    let page: NightPlan.Page

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "shoeprints.fill").foregroundStyle(.tint).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("\(number). \(page.title)").font(.headline)
                Text(page.text).font(.subheadline)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.black.opacity(0.3), in: .rect(cornerRadius: 14))
        .accessibilityElement(children: .combine)
    }
}

/// Kiçik ekranda və ya iri şriftdə məzmun sığmırsa, sürüşür; sığırsa, ortada durur.
struct FittingScroll<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        GeometryReader { area in
            ScrollView {
                content.frame(maxWidth: .infinity, minHeight: area.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
        }
    }
}
