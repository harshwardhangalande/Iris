import SwiftUI

/// Shared by the running timer and a separate, non-recording preview window.
struct SceneBreakScreen<Controls: View>: View {
    private typealias Design = IrisDesign.Scene
    private typealias Space = IrisDesign.Space
    let scene: BreakScene
    let type: BreakType
    let seconds: Int
    let progress: CGFloat
    let guidance: String
    let primary: Bool
    let breathing: Bool
    let animate: Bool
    let controls: Controls
    let appearance: IrisDesign.Appearance
    private var reduceMotion: Bool { appearance.reduceMotion }

    private var time: String {
        seconds >= 60 ? String(format: "%d:%02d", seconds / 60, seconds % 60) : "\(seconds)s"
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let portrait = w < h * 1.15
            let scale = min(w / (portrait ? 880 : Design.width), h / (portrait ? 1360 : 900))
            let base = scene == .daylight ? Design.paper : Design.night
            ZStack {
                base
                BreakSceneArtwork(scene: scene, progress: progress, animate: animate && !reduceMotion)
                    .frame(width: w, height: portrait ? w * Design.height / Design.width : h)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                if portrait {
                    let top = max(0.5, 1 - w * Design.height / (max(1, h) * Design.width))
                    LinearGradient(stops: [.init(color: base, location: top),
                                           .init(color: IrisDesign.clear, location: min(1, top + 0.18))],
                                   startPoint: .top, endPoint: .bottom)
                }
                if appearance.increasedContrast { base.opacity(0.52) }
                VStack(alignment: .leading, spacing: Space.large) {
                    Text(type == .shortBreak ? "SHORT BREAK" : type.subtitle.uppercased())
                        .font(Design.label).tracking(Design.tracking)
                    Text(type == .shortBreak ? "Rest your eyes" : type.title)
                        .font(Design.heading).lineLimit(2).minimumScaleFactor(0.6)
                        .accessibilityAddTraits(.isHeader)
                    Text(time).font(Design.digits).lineLimit(1).minimumScaleFactor(0.6)
                        .accessibilityLabel(Text("\(seconds) seconds remaining"))
                    Text(guidance).font(Design.guidance)
                        .frame(maxWidth: Design.column, alignment: .leading)
                        .lineLimit(3).minimumScaleFactor(0.72)
                    if primary && breathing && reduceMotion {
                        Label("Look 20 ft away", systemImage: "wind").font(Design.label)
                    } else if primary && breathing {
                        TimelineView(.periodic(from: .now, by: 1)) { timeline in
                            let cue = breakBreathingMetrics(at: timeline.date).cue
                            Label(cue, systemImage: "wind").font(Design.label)
                        }
                    }
                    if primary {
                        controls.padding(.top, Space.small)
                    }
                }
                .foregroundStyle(Design.ink(scene))
                .frame(width: Design.column, alignment: .leading)
                .scaleEffect(scale)
                .position(x: portrait ? w / 2 : w * 0.314, y: portrait ? h * 0.31 : h * 0.49)
            }
            .frame(width: w, height: h).clipped()
        }
        .environment(\.colorScheme, scene == .daylight ? .light : .dark)
        .ignoresSafeArea()
    }
}

struct SceneControl: View {
    let title: String
    let icon: String
    let appearance: IrisDesign.Appearance
    var body: some View {
        Label(title, systemImage: icon)
            .font(IrisDesign.Scene.action)
            .lineLimit(1).minimumScaleFactor(0.72)
            .padding(.horizontal, IrisDesign.Space.regular)
            .padding(.vertical, IrisDesign.Space.regular)
            .modifier(IrisDesign.Glass(shape: Capsule(), role: .sceneAction, appearance: appearance))
            .contentShape(Capsule())
    }
}
