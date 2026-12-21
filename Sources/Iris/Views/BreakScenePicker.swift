import SwiftUI

struct BreakScenePicker: View {
    private typealias Space = IrisDesign.Space
    private typealias TypeStyle = IrisDesign.Typography
    private typealias Layout = IrisDesign.Scene
    @ObservedObject var settings: AppSettings
    let appearance: IrisDesign.Appearance
    @Binding var editingLong: Bool
    private final class Hover: ObservableObject { @Published var scene: BreakScene? }
    @StateObject private var hover = Hover()

    private var selection: Binding<BreakScene> {
        editingLong && settings.separateLongScene ? $settings.longScene : $settings.breakScene
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.regular) {
            if settings.separateLongScene {
                Picker("Choose a scene for", selection: $editingLong) {
                    Text("Short & custom").tag(false)
                    Text("Long breaks").tag(true)
                }.labelsHidden().pickerStyle(.segmented)
            }
            preview
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Space.small), count: 3),
                      spacing: Space.regular) {
                ForEach(BreakScene.allCases) { scene in
                    tile(scene)
                }
            }
            if selection.wrappedValue == .dynamic {
                Text("At the start of each break, Iris uses local time. Daylight Folds starts at 6 am, Still Water at 10 am, Flight Path at 4 pm, Petal Drift at 7 pm and Lunar Thread at 10 pm.")
                    .font(TypeStyle.body).foregroundStyle(appearance.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Divider()
            Toggle("Use the same scene for all breaks", isOn: Binding(
                get: { !settings.separateLongScene },
                set: { same in
                    settings.separateLongScene = !same
                    editingLong = !same
                }))
            Toggle("Animate the scene", isOn: $settings.sceneMotion)
                .disabled(appearance.reduceMotion)
            if appearance.reduceMotion {
                Text("Reduce Motion keeps scene changes still.").font(TypeStyle.caption)
            }
            Toggle("Show the breathing guide", isOn: $settings.showBreathingGuide)
        }
        .toggleStyle(.checkbox)
        .onDisappear { hover.scene = nil }
    }

    private var preview: some View {
        let selected = hover.scene ?? selection.wrappedValue
        let current = selected.resolved(at: Date())
        return ZStack(alignment: .leading) {
            BreakSceneArtwork(scene: current, progress: 0.72, animate: settings.sceneMotion && !appearance.reduceMotion)
                .id(current)
            VStack(alignment: .leading, spacing: Space.tight) {
                Text(selected == .dynamic ? "Dynamic · Now" : "Paper & Bloom").font(TypeStyle.caption)
                Text(current.title).font(TypeStyle.title)
            }
            .foregroundStyle(Layout.ink(current))
            .padding(.leading, Space.large)
        }
        .frame(height: Layout.hero)
        .clipShape(IrisDesign.Settings.group)
    }

    private func tile(_ scene: BreakScene) -> some View {
        let selected = selection.wrappedValue == scene
        let focused = hover.scene == scene
        let frame = RoundedRectangle(cornerRadius: IrisDesign.Radius.medium, style: .continuous)
        return Button {
            selection.wrappedValue = scene
        } label: {
            VStack(spacing: Space.tight) {
                ZStack {
                    if scene == .dynamic {
                        HStack(spacing: Space.zero) {
                            ForEach([BreakScene.daylight, .water, .flight, .petal, .lunar]) { item in
                                BreakSceneArtwork(scene: item, progress: 0.5, animate: false, thumbnail: true)
                                    .frame(maxWidth: .infinity)
                            }
                        }
                        Image(systemName: "circle.lefthalf.filled")
                            .font(IrisDesign.Icon.featured).foregroundStyle(Layout.speck)
                            .padding(Space.small).background(Layout.selection, in: Circle())
                    } else {
                        BreakSceneArtwork(scene: scene, progress: focused ? 0.8 : 0.3,
                                          animate: focused && settings.sceneMotion && !appearance.reduceMotion)
                    }
                }
                .frame(height: Layout.thumbnail)
                .clipShape(frame)
                .overlay(frame.strokeBorder(selected ? appearance.accent : appearance.groupEdge,
                                            lineWidth: selected ? IrisDesign.Settings.focus : appearance.lineWidth))
                .overlay(alignment: .topLeading) {
                    if selected {
                        Image(systemName: "checkmark.circle.fill")
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(appearance.onAccent, appearance.accent)
                            .font(IrisDesign.Icon.featured)
                            .padding(Space.tight)
                    }
                }
                Text(scene.title).font(TypeStyle.action).lineLimit(1)
                    .foregroundStyle(selected ? appearance.accent : appearance.primary)
            }.contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { inside in
            if inside { hover.scene = scene }
            else if focused { hover.scene = nil }
        }
        .accessibilityLabel(scene.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
