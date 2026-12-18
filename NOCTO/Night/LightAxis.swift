import SwiftUI
import NOCTOCore

struct LightAxis: View {
    @EnvironmentObject private var session: NightSession
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    private var reduceMotion: Bool { systemReduceMotion || OneHorizon.lessMotion }
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var glowing = false
    var compact = false

    private var moment: SofiaNight { session.moment }

    private var phase: String {
        if moment.isDaytime { return "Преди вечерта" }
        switch moment.step {
        case 0...10: return "Ранен старт"
        case 11...19: return "Вечерен ритъм"
        case 20...27: return "След полунощ"
        case 28...39: return "Късна нощ"
        default: return "Финал на нощта"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    heading.fixedSize()
                    Spacer()
                    readout.fixedSize()
                }
                VStack(alignment: .leading, spacing: 6) {
                    heading
                    readout
                }
            }
            if !compact {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 4) { modes }.fixedSize(horizontal: true, vertical: false)
                    VStack(alignment: .leading, spacing: 0) { modes }
                }
            }
            if moment.isDaytime {
                Button("Планирай от 19:00") { session.move(to: 0) }.frame(minHeight: 44)
            } else {
                if !compact { wave.frame(height: 32).accessibilityHidden(true) }
                track
                if !typeSize.isAccessibilitySize {
                    tickLabels
                }
            }
        }
        .nightPanel(glass: true)
    }

    private var tickLabels: some View {
        HStack {
            Text("19:00")
            Spacer()
            Text("06:00")
        }
        .overlay {
            GeometryReader { proxy in
                Text("00:00").position(x: 7 + (proxy.size.width - 14) * 20 / 44, y: proxy.size.height / 2)
            }
        }
        .font(.caption.monospacedDigit())
        .foregroundStyle(NoctoTheme.textSecondary)
        .accessibilityHidden(true)
    }

    private var heading: some View {
        Text(typeSize.isAccessibilitySize ? "Светлинна ос на нощта" : "Светлинна ос · \(moment.weekday.shortLabel)")
            .font(.caption.weight(.medium))
            .accessibilityLabel("Светлинна ос на нощта")
            .foregroundStyle(NoctoTheme.textSecondary)
    }

    private var readout: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 6))
        return layout {
            Text(phase).font(.caption.bold()).foregroundStyle(NoctoTheme.accent)
            Text(moment.time).font(.headline.monospacedDigit())
                .contentTransition(reduceMotion ? .identity : .numericText())
                .accessibilityIdentifier("night-time")
        }
    }

    @ViewBuilder private var modes: some View {
        ForEach(NightSession.Mode.allCases, id: \.self) { mode in
            NightChip(title: mode.rawValue, selected: session.mode == mode) { session.choose(mode) }
        }
    }

    private var wave: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let curve = Path { path in
                path.move(to: CGPoint(x: 0, y: 29))
                path.addCurve(to: CGPoint(x: width * 0.42, y: 5),
                              control1: CGPoint(x: width * 0.17, y: 27), control2: CGPoint(x: width * 0.29, y: 7))
                path.addCurve(to: CGPoint(x: width, y: 29),
                              control1: CGPoint(x: width * 0.58, y: 3), control2: CGPoint(x: width * 0.73, y: 21))
            }
            let lilac = Color(hex: "#A690FF")
            curve.stroke(LinearGradient(colors: [lilac, NoctoTheme.accent, lilac],
                                        startPoint: .leading, endPoint: .trailing), lineWidth: 1.8)
                .shadow(color: NoctoTheme.accent.opacity(0.55), radius: 5)
            Circle().fill(NoctoTheme.accent).frame(width: 5, height: 5).position(x: width * 0.42, y: 5)
        }
    }

    private var track: some View {
        GeometryReader { proxy in
            let width = max(1, proxy.size.width - 14)
            let center = 7 + width * CGFloat(moment.step) / 44
            ZStack {
                LinearGradient(colors: [NoctoTheme.ultraviolet, NoctoTheme.accent, .gray, NoctoTheme.ultraviolet],
                               startPoint: .leading, endPoint: .trailing)
                    .frame(width: width, height: 2)
                ForEach([0, 20, 44], id: \.self) { tick in
                    Capsule().fill(.white.opacity(0.65)).frame(width: 2, height: tick == 20 ? 13 : 8)
                        .position(x: 7 + width * CGFloat(tick) / 44, y: 22)
                }
                Circle().fill(.white).frame(width: 13, height: 13)
                    .overlay(Circle().strokeBorder(NoctoTheme.accent, lineWidth: 2))
                    .shadow(color: NoctoTheme.accent, radius: glowing && !reduceMotion ? 11 : 4)
                    .position(x: center, y: 22)
                    .onAppear {
                        if !reduceMotion {
                            withAnimation(.easeInOut(duration: 1.3).repeatForever(autoreverses: true)) { glowing = true }
                        }
                    }
            }
            .frame(width: proxy.size.width, height: 44)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                let step = Int(((value.location.x - 7) / width * 44).rounded())
                if step != moment.step { session.move(to: step) }
            })
        }
        .frame(height: 44)
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("night-axis")
        .accessibilityLabel("Час за вечерта")
        .accessibilityValue(moment.time)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: session.move(to: moment.step + 1)
            case .decrement:
                guard moment.step > 0 else { return }
                var earlier = moment.step - 1
                while earlier > 0 && moment.selecting(earlier).step == moment.step { earlier -= 1 }
                session.move(to: earlier)
            @unknown default: break
            }
        }
    }
}
