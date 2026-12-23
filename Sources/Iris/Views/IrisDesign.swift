import SwiftUI

/// Visual decisions only. Timing here is for drawing, never for scheduling breaks.
@usableFromInline
enum IrisDesign {
    // Preserved public default for existing VisualEffectBlur callers.
    @usableFromInline static let legacyBlurRadius: CGFloat = 14

    static let clear = Color.clear

    enum Space {
        static let zero: CGFloat = 0
        static let tight: CGFloat = 4
        static let small: CGFloat = 8
        static let compact: CGFloat = 12
        static let regular: CGFloat = 16
        static let medium: CGFloat = 20
        static let large: CGFloat = 24
        static let roomy: CGFloat = 32
        static let wide: CGFloat = 40
        static let generous: CGFloat = 48
    }

    enum Radius {
        static let small: CGFloat = 8
        static let medium: CGFloat = 12
        static let large: CGFloat = 20
        static let popover: CGFloat = 32
        static let capsule = Capsule()
    }

    enum Typography {
        static let display = Font.system(size: 48, weight: .medium, design: .rounded).monospacedDigit()
        static let title = Font.system(size: 24, weight: .semibold)
        static let heading = Font.system(size: 16, weight: .semibold)
        static let action = Font.system(size: 13, weight: .semibold)
        static let body = Font.system(size: 13)
        static let caption = Font.system(size: 11, weight: .medium)
    }

    enum Icon {
        static let inline = Font.system(size: 14, weight: .medium)
        static let toolbar = Font.system(size: 16, weight: .medium)
        static let featured = Font.system(size: 20, weight: .medium)
    }

    enum Motion {
        static let press = Animation.easeOut(duration: 0.10)
        static let hover = Animation.easeOut(duration: 0.14)
        static let transition = Animation.easeInOut(duration: 0.20)
        static let unfold = Animation.timingCurve(0.2, 0.8, 0.3, 1, duration: 0.62)
        static let present = Animation.spring(response: 0.36, dampingFraction: 0.88)
        static let reflow = Animation.spring(response: 0.26, dampingFraction: 0.90)

        // Linear playhead. Petals ease independently within each habit.
        static func bloom(from previous: Int, to stage: Int) -> Animation {
            let duration = 1.2 + 0.18 * Double(max(0, stage - previous - 1))
            return .linear(duration: duration)
        }
    }

    enum Elevation {
        case flat, raised, floating

        // A native floating window already casts its own shadow.
        func shadow(dark: Bool, nativeDepth: Bool) -> (color: Color, radius: CGFloat, y: CGFloat) {
            if nativeDepth { return (clear, 0, 0) }
            switch self {
            case .flat: return (clear, 0, 0)
            case .raised: return (.black.opacity(dark ? 0.16 : 0.08), 6, 2)
            case .floating: return (.black.opacity(dark ? 0.28 : 0.12), 16, 6)
            }
        }
    }

    enum Settings {
        static let minimum = CGSize(width: 740, height: 490)
        static let preferred = CGSize(width: 760, height: 650)
        static let sidebar: CGFloat = 208
        static let detail: CGFloat = 460
        static let group = RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
        static let focus: CGFloat = 2
        static let outerStroke: CGFloat = 7
        static let middleStroke: CGFloat = 4.5
        static let innerStroke: CGFloat = 3.5
        static let iconBlur: CGFloat = 10
        static let iconLift: CGFloat = 5
        static let orbBlur: CGFloat = 3
        static let orbLift: CGFloat = 1.5
        static let quiet = 0.03, faint = 0.08, wash = 0.12, tinted = 0.20
        static let shade = 0.28, muted = 0.55, strong = 0.85
        static let generalBadge = PlayfulColor.primary
        static let soundBadge = PlayfulColor.secondary
        static let aboutBadge = PlayfulColor.skyBlue
        static let white = Color.white, black = Color.black
        static let hair: CGFloat = 4
        static let dot: CGFloat = 5
        static let keyDot: CGFloat = 6
        static let indicator: CGFloat = 7
        static let orbCore: CGFloat = 13
        static let swatch: CGFloat = 14
        static let icon: CGFloat = 18
        static let badge: CGFloat = 20
        static let glyph: CGFloat = 22
        static let thumbnail: CGFloat = 24
        static let unit: CGFloat = 32
        static let miniOrb: CGFloat = 32
        static let target: CGFloat = 32
        static let row: CGFloat = 36
        static let sample: CGFloat = 36
        static let day: CGFloat = 44
        static let readout: CGFloat = 52
        static let orb: CGFloat = 52
        static let field: CGFloat = 56
        static let innerDial: CGFloat = 68
        static let appIcon: CGFloat = 72
        static let preview: CGFloat = 80
        static let dial: CGFloat = 86
        static let tile: CGFloat = 88
        static let halo: CGFloat = 104
        static let time: CGFloat = 112
        static let slider: CGFloat = 144
        static let menu: CGFloat = 156
        static let banner: CGFloat = 160
        static let picker: CGFloat = 196
        static let night = Color(red: 0.08, green: 0.09, blue: 0.12)
        static let dusk = Color(red: 0.11, green: 0.13, blue: 0.16)
        static let glass = Color(red: 0.1, green: 0.1, blue: 0.4)
        static let darkGlass = Color(red: 0.2, green: 0.15, blue: 0.5)
        static let purple = Color(red: 0.60, green: 0.35, blue: 0.90)
        static let gold = Color(red: 0.98, green: 0.72, blue: 0.20)
        static let emerald = Color(red: 0.10, green: 0.85, blue: 0.80)
        static let sky = Color(red: 0.30, green: 0.70, blue: 0.98)
        static let danger = Color(red: 0.98, green: 0.35, blue: 0.35)
    }

    enum PaperAndBloom {
        static let champagne = Appearance.rgb(0xFFE5BD)
        static let apricot = Appearance.rgb(0xFFA382)
        static let petalLight = [champagne.opacity(0.85), apricot.opacity(0.52),
                                 Appearance.rgb(0xF68AA9).opacity(0.24), clear]
    }

    enum Reminder {
        static let hairline: CGFloat = 0.75
        static let pillPitch = Space.wide * 2
        static let badgeHeight: CGFloat = 2
        static let mask = Color.white
        static let shadow = Color.black.opacity(0.19)
        static let smokedInk = Appearance.rgb(0x0C0912)
        static let rose = Appearance.rgb(0xFFA2B9)
        static let panelBackground = NSColor.clear
        static let roseLight = Appearance.rgb(0xFF82A4)
        static let roseWarm = Appearance.rgb(0xFF967F)
        static let roseWash = smokedInk.opacity(0.30)
        static let minimumHit: CGFloat = Space.roomy + Space.tight
        static let minimumOrbWidth: CGFloat = Space.generous
        static let minStroke: CGFloat = 1.5
        static let orbRim = [Color.white.opacity(0.46), clear, PaperAndBloom.champagne.opacity(0.23)]
        static let vapor = LinearGradient(colors: [smokedInk.opacity(0.54), smokedInk.opacity(0.50),
                                                   smokedInk.opacity(0.25)], startPoint: .top, endPoint: .bottom)
        static let rim = LinearGradient(stops: [
            .init(color: mask.opacity(0.58), location: 0),
            .init(color: mask.opacity(0.06), location: 0.27),
            .init(color: clear, location: 0.57),
            .init(color: PaperAndBloom.champagne.opacity(0.50), location: 1)
        ], startPoint: .topLeading, endPoint: .bottomTrailing)

        static func supportsGlass(opaque: Bool) -> Bool {
            #if compiler(>=6.2)
            if #available(macOS 26.0, *) { return !opaque }
            #endif
            return false
        }
    }

    /// The same glass surface follows the expanded reminder, checkmark and orb as they resize.
    /// Place the readability wash inside the shape so the edges can still refract.
    struct ReminderGlass<S: InsettableShape>: ViewModifier {
        let shape: S
        let palette: GlassPillPalette
        let native: Bool
        let opaque: Bool
        let contrast: Bool
        let reduceMotion: Bool
        var secondary = false
        var rimOpacity = 1.0

        @ViewBuilder
        func body(content: Content) -> some View {
            let outlined = content.overlay {
                if contrast || opaque {
                    shape.strokeBorder(palette.textInk.opacity(contrast ? 0.88 : 0.28),
                                       lineWidth: Reminder.hairline * (contrast ? 2 : 1))
                        .allowsHitTesting(false)
                } else {
                    shape.strokeBorder(Reminder.rim, lineWidth: Reminder.hairline)
                        .opacity(rimOpacity).allowsHitTesting(false)
                }
            }
            let fill = secondary ? palette.checkBodyColor : palette.pillBodyColor
            Group {
                if opaque {
                    outlined.background(shape.fill(fill))
                } else {
                    #if compiler(>=6.2)
                    if #available(macOS 26.0, *), native {
                        let tint = secondary ? palette.checkLiquidGlassTint : palette.liquidGlassTint
                        outlined
                            .background(shape.fill(Reminder.vapor))
                            .glassEffect(.clear.tint(tint).interactive(!reduceMotion), in: shape)
                    } else {
                        outlined.background(shape.fill(fill)).background(.regularMaterial, in: shape)
                    }
                    #else
                    outlined.background(shape.fill(fill)).background(.regularMaterial, in: shape)
                    #endif
                }
            }
            .shadow(color: Reminder.shadow, radius: Space.small, y: Space.tight)
        }
    }

    enum Flight {
        static let dotted = StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [1, 5])
        static let solid = StrokeStyle(lineWidth: 2.5, lineCap: .round)
        static let marker: CGFloat = 3.5
        static let violet = [0xCAACFF, 0x8853D9, 0x492686].map(Appearance.rgb)
        static let lilac = [0xF9E1FF, 0xBE8BFF, 0x8050D8].map(Appearance.rgb)
        static let tail = [0xFFDEB9, 0xFF998F, 0xB35BD2].map(Appearance.rgb)
        static let body = [0xB657C4, 0x8336BA, 0x58239D].map(Appearance.rgb)
        static let peach = [PaperAndBloom.champagne, PaperAndBloom.apricot]
        static let wing = [PaperAndBloom.champagne, Appearance.rgb(0xFFBC99), Appearance.rgb(0xC268C0)]
        static let cream = [Appearance.rgb(0xFFF7E5), PaperAndBloom.champagne]
        static let shadow = [0x8F49CE, 0x431379].map(Appearance.rgb)
        static let crease = [0x9532B5, 0x6A2FA1].map(Appearance.rgb)
    }

    enum Approach {
        static let edgeHeight = Space.medium
        static let panelBackground = NSColor.clear
        static let edgeCrane = CGSize(width: 12, height: 6)
        static let fadeTime: TimeInterval = 0.14
        static let crane = CGSize(width: 20, height: 12)
        static let menu = CGSize(width: 76, height: 18)
        static let trail = CGSize(width: 96, height: 20)
        static let capsule = CGSize(width: 224, height: Space.wide)
        static let cursor = CGSize(width: 144, height: Space.roomy)
        static let pathWidth: CGFloat = 2
        static let guide = StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [1, 5])
        static let dots = StrokeStyle(lineWidth: 1.25, lineCap: .round, dash: [1, 5])
        static let ink = Appearance.rgb(0x291D44)
        static let colors = [Appearance.rgb(0xB891FF), Appearance.rgb(0xF199BF), PaperAndBloom.apricot, PaperAndBloom.champagne]
        static let guardWidth: CGFloat = 1
        static let fadeDistance = Space.generous
        static let curve: CGFloat = 1.5
        static let bead: CGFloat = 2.5
    }

    enum Now {
        static let panel = CGSize(width: 364, height: 322)
        static let header = Space.roomy
        static let readout: CGFloat = 112
        static let artworkWidth: CGFloat = 156
        static let flightHeight = readout + Space.regular + track
        static let dot = Space.tight + Space.tight / 2
        static let maxDots = 12
        static let track = Space.tight
        static let button = Space.wide
        static let snooze: CGFloat = 148
        static let summary = Space.wide + Space.tight
        static let edge: CGFloat = 1
        static let verticalInset = Space.regular + edge
        static let minimumDigitScale: CGFloat = 0.68
    }

    enum Stats {
        static let hero = Now.readout + Space.large
        static let bloomWidth: CGFloat = 172
        static let bloomHeight = Now.readout
        static let bloomLabel = Space.regular + Space.tight
        static let summary = Space.generous + Space.small
        static let metricDivider = Space.large
        static let plotHeight = Space.roomy
        static let bar = Space.small
        static let dateTarget = Space.roomy
        static let dayArrow = Space.large + Space.tight
        // Mirror the three-button toolbar to center the date.
        static let toolbarWidth = Now.header * 3 + Space.tight
        static let monthMetrics = Space.roomy + Space.tight
        static let weekday = Space.regular
        static let daysPerWeek = 7
        static let rankRow = Space.large
        static let minimumScale: CGFloat = 0.85
    }

    /// Resolve the environment at the boundary so all children see the same palette and motion.
    struct Appearance {
        let dark: Bool
        let theme: IrisColorTheme
        let increasedContrast: Bool
        let reduceTransparency: Bool
        let reduceMotion: Bool

        private func pair(_ light: UInt32, _ dark: UInt32) -> Color {
            Self.rgb(self.dark ? dark : light)
        }

        fileprivate static func rgb(_ rgb: UInt32) -> Color {
            return Color(.sRGB, red: Double(rgb >> 16) / 255,
                         green: Double((rgb >> 8) & 255) / 255, blue: Double(rgb & 255) / 255)
        }

        var settingsCanvas: Color { pair(0xF3F4F6, 0x1B1C1E) }
        var settingsGroup: Color { pair(0xFFFFFF, 0x27282B) }
        var groupEdge: Color { increasedContrast ? primary : primary.opacity(Settings.faint) }
        var sidebarLight: LinearGradient {
            LinearGradient(colors: [accent.opacity(Settings.tinted), clear, scoreMarker.opacity(Settings.wash)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        }
        var settingsTint: Color { increasedContrast ? .accentColor : accent }
        var danger: Color { pair(0xAD193A, 0xFF9BAB) }
        var info: Color { pair(0x174FA5, 0x9CCBFF) }

        func reportInk(_ index: ScreenScoreIndex) -> Color {
            if increasedContrast { return primary }
            switch index {
            case .notEnoughData: return secondary
            case .optimal: return success
            case .balanced: return info
            case .moderate: return warning
            case .fatigued: return danger
            }
        }

        var background: Color { pair(0xF4F7F6, 0x10191C) }
        var surface: Color { pair(0xFFFFFF, 0x1A272B) }
        var primary: Color { pair(0x161616, 0xFFFFFF) }
        var secondary: Color { increasedContrast ? primary : pair(0x383838, 0xD1D1D1) }
        var success: Color { pair(0x21643F, 0x93DCAC) }
        var warning: Color { pair(0x894604, 0xFFC477) }
        var boundary: Color { increasedContrast ? primary : pair(0x667D78, 0x93A9A6) }
        var accent: Color {
            if increasedContrast { return primary }
            switch theme {
            case .biophilicSage: return pair(0x08654F, 0x82E1C3)
            case .indigoApricot: return pair(0x374FAE, 0xB3C2FF)
            case .playfulMatcha: return pair(0x296537, 0xA6E89A)
            }
        }
        // The three metric markers also differ by shape. Keep labels in neutral ink.
        var scoreMarker: Color { pair(0x6441BE, 0xC2AAFF) }
        var breakMarker: Color { warning }
        var habitMarker: Color { pair(0x026459, 0x69DECF) }
        var artworkLight: Gradient {
            let lavender = pair(0x9565DB, 0xBB82FF)
            return Gradient(colors: [lavender.opacity(dark ? 0.38 : 0.25),
                                     lavender.opacity(dark ? 0.18 : 0.12), lavender.opacity(0)])
        }
        var highlight: Color { accent.opacity(increasedContrast ? 0.18 : 0.12) }
        var unavailable: Color { increasedContrast ? secondary : primary.opacity(0.58) }

        func dayFill(_ index: ScreenScoreIndex) -> Color {
            let tint: Color
            switch index {
            case .notEnoughData: return control
            case .optimal: tint = success
            case .balanced: tint = pair(0x185BC4, 0x8CC4FF)
            case .moderate: tint = warning
            case .fatigued: tint = pair(0xBF2045, 0xFF8A96)
            }
            return tint.opacity(increasedContrast ? 0.24 : 0.20)
        }

        var onAccent: Color { increasedContrast ? surface : pair(0xFFFFFF, 0x0E2221) }
        var opaque: Bool { increasedContrast || reduceTransparency }
        var lineWidth: CGFloat { increasedContrast ? 2 : 1 }
        var separator: Color { increasedContrast ? primary : primary.opacity(0.15) }
        // Keep a distinct leading segment even over a dark desktop in light mode.
        var progressInk: Color {
            if dark || opaque { return accent }
            switch theme {
            case .biophilicSage: return Self.rgb(0x034D3B)
            case .indigoApricot: return Self.rgb(0x2A388A)
            case .playfulMatcha: return Self.rgb(0x1C4B29)
            }
        }
        var flightGuide: Color { primary.opacity(0.52) }
        var flightTip: Color { pair(0x8F370C, 0xFFDB99) }
        var flightGradient: Gradient {
            Gradient(colors: [pair(0x12507A, 0x82E3FF), pair(0x473482, 0xCEC3FF),
                              pair(0x762447, 0xFFCFA4)])
        }
        var flightWash: Color { opaque ? clear : pair(0x785DE0, 0x9461DA).opacity(0.10) }
        var track: Color { increasedContrast ? primary.opacity(0.36) : separator }
        var control: Color { increasedContrast ? surface : primary.opacity(0.06) }
        var controlBorder: Color { increasedContrast ? primary : boundary.opacity(0.48) }
        var hover: Color { primary.opacity(increasedContrast ? 0.15 : 0.08) }
        var press: Color { primary.opacity(0.14) }
        // Leave the wallpaper visible while keeping captions legible over bright windows.
        var glassWash: Color { (dark ? Color.black : Color.white).opacity(dark ? 0.54 : 0.55) }
        var actionWash: Color { opaque ? accent : accent.opacity(0.90) }
        var interactive: Bool { !reduceMotion && !opaque }
        func motion(_ animation: Animation) -> Animation? { reduceMotion ? nil : animation }
    }

    enum GlassRole { case panel, popover, popoverAction, sceneAction, toolbar, action, prominent }

    // Carry the tint to the edge so the glass never exposes a band of untinted backdrop.
    private enum Lens {
        static let rim: CGFloat = 0.85
        static let gleam = AngularGradient(
            colors: [.white.opacity(0.1), .white.opacity(0.86), .white.opacity(0.12),
                     .black.opacity(0.23), .white.opacity(0.16), .white.opacity(0.96),
                     .white.opacity(0.18), .black.opacity(0.25), .white.opacity(0.1)],
            center: .center)
        static let hairline: CGFloat = 0.5
        static func outline(dark: Bool) -> LinearGradient {
            let ink = dark ? Color.white : Color.black
            return LinearGradient(colors: [ink.opacity(0.28), ink.opacity(0.09), ink.opacity(0.17)],
                                  startPoint: .topLeading, endPoint: .bottomTrailing)
        }
        static func tint(dark: Bool) -> Color {
            dark ? Color.black.opacity(0.78) : Color.white.opacity(0.76)
        }
    }

    /// Use a single material per shape. A nonactivating panel can lose the system
    /// button tint, so keep the theme color in the prominent label's background.
    struct Glass<S: InsettableShape>: ViewModifier {
        let shape: S
        let role: GlassRole
        let appearance: Appearance
        @Environment(\.isEnabled) private var enabled

        func body(content: Content) -> some View {
            if appearance.opaque {
                content.background(fallback)
            } else {
                #if compiler(>=6.2)
                if #available(macOS 26, *) {
                    if role == .popover {
                        content
                            .glassEffect(.clear, in: shape)
                            .overlay {
                                shape.fill(Lens.tint(dark: appearance.dark))
                                    .overlay(shape.strokeBorder(Lens.outline(dark: appearance.dark),
                                                                lineWidth: Lens.hairline))
                                    .allowsHitTesting(false)
                            }
                    } else if role == .toolbar || role == .popoverAction || role == .sceneAction {
                        content
                            .background(shape.fill(Lens.tint(dark: appearance.dark).opacity(0.28)))
                            .glassEffect(.clear.interactive(enabled && appearance.interactive), in: shape)
                            .overlay(shape.strokeBorder(Lens.gleam, lineWidth: Lens.rim)
                                .allowsHitTesting(false))
                    } else {
                        let isAction = role == .action || role == .prominent
                        content
                            .background {
                                if role == .panel {
                                    shape.fill(appearance.glassWash)
                                } else if role == .prominent {
                                    shape.fill(appearance.actionWash)
                                }
                            }
                            .glassEffect(.regular.interactive(isAction && enabled && appearance.interactive), in: shape)
                    }
                } else {
                    content.background(fallback)
                }
                #else
                content.background(fallback)
                #endif
            }
        }

        @ViewBuilder private var fallback: some View {
            if (role == .panel || role == .popover || role == .sceneAction) && !appearance.opaque {
                shape.fill(.regularMaterial)
                    .overlay(shape.fill(appearance.glassWash))
                    .overlay(shape.strokeBorder(appearance.separator, lineWidth: appearance.lineWidth))
            } else if role == .prominent {
                shape.fill(appearance.accent)
            } else {
                let panel = role == .panel || role == .popover || role == .sceneAction
                shape.fill(panel ? appearance.surface : appearance.control)
                    .overlay(shape.strokeBorder(panel ? appearance.boundary : appearance.controlBorder,
                                                lineWidth: appearance.lineWidth))
            }
        }
    }
}

extension GraphicsContext {
    /// The light falls to zero inside the artwork so it never reaches the panel rim.
    func artworkLight(in bounds: CGRect, appearance: IrisDesign.Appearance, strength: Double = 1) {
        guard !appearance.opaque else { return }
        var light = self
        light.opacity *= strength
        light.translateBy(x: bounds.midX, y: bounds.midY)
        light.scaleBy(x: 1, y: bounds.height / bounds.width)
        let radius = bounds.width / 2
        let area = CGRect(x: -radius, y: -radius, width: bounds.width, height: bounds.width)
        light.fill(Path(ellipseIn: area), with: .radialGradient(
            appearance.artworkLight, center: .zero, startRadius: .zero, endRadius: radius))
    }
}

extension IrisColorTheme {
    var panelTint: Color {
        switch self {
        case .biophilicSage: return Color(red: 0.47, green: 0.90, blue: 0.77)
        case .indigoApricot: return Color(red: 0.68, green: 0.76, blue: 1)
        case .playfulMatcha: return Color(red: 0.65, green: 0.91, blue: 0.61)
        }
    }
}

extension IrisDesign {
    // Keep the original palette and typography of saved break styles.
    enum ClassicBreak {
        static let ink = Color.white
        static let shade = Color.black
        static let horizon = Color(red: 0.045, green: 0.09, blue: 0.105)
        static let haloStart = Color(red: 0.10, green: 0.85, blue: 0.80)
        static let haloEnd = Color(red: 0.20, green: 0.95, blue: 0.70)
        static let card = Color(red: 0.05, green: 0.10, blue: 0.12)
        static let pill = Color(red: 0.13, green: 0.13, blue: 0.15)
        static let reveal = Animation.spring(response: 0.56, dampingFraction: 0.86)
        static let tick = Animation.spring(response: 0.25, dampingFraction: 0.8)
        static let progress = Animation.linear(duration: 1.0)
        static let demoIcon = Font.system(size: 11, weight: .bold)
        static let demoText = Font.system(size: 12, weight: .semibold, design: .rounded)
        static let label = Font.system(size: 11, weight: .bold, design: .rounded)
        static let title = Font.system(size: 34, weight: .medium, design: .rounded)
        static let time = Font.system(size: 40, weight: .semibold, design: .rounded)
        static let caption = Font.system(size: 11, weight: .medium, design: .rounded)
        static let guidance = Font.system(size: 15, weight: .regular, design: .rounded)
        static let notification = Font.system(size: 13, weight: .medium, design: .rounded)
        static let secondaryLabel = Font.system(size: 12, weight: .bold, design: .rounded)
        static let secondaryTime = Font.system(size: 64, weight: .bold, design: .rounded)
        static let secondaryGuidance = Font.system(size: 16, weight: .medium, design: .rounded)
        static let cue = Font.system(size: 11, weight: .semibold, design: .rounded)
    }

    /// Design coordinates for the 16:10 break canvas, scaled at the display boundary.
    enum Scene {
        static let width: CGFloat = 1600
        static let height: CGFloat = 1000
        static let label = Font.system(size: 24, weight: .semibold)
        static let heading = Font.system(size: 60, weight: .semibold)
        static let digits = Font.system(size: 168, weight: .medium, design: .rounded).monospacedDigit()
        static let guidance = Font.system(size: 32)
        static let action = Font.system(size: 24, weight: .semibold)
        static let tracking: CGFloat = 6
        static let column: CGFloat = 660
        static let thumbnail: CGFloat = 76
        static let hero: CGFloat = 144
        static let travel = Animation.easeInOut(duration: 0.85)
        static let arrival = Animation.easeOut(duration: 1.32)
        static let previewSeconds = 5
        static let plum = Appearance.rgb(0x361432)
        static let night = Appearance.rgb(0x09091A)
        static let paper = Appearance.rgb(0xFAE7D4)
        static let violet = Appearance.rgb(0x884AAF)
        static let gold = Appearance.rgb(0xFFDA92)
        static let amber = Appearance.rgb(0xBD5709)
        static let mint = Appearance.rgb(0x79E7CF)
        static let rose = Appearance.rgb(0xEE8D98)
        static let orchid = Appearance.rgb(0xBF8DF9)
        static let trail = Gradient(colors: [Appearance.rgb(0x84D9F7), orchid, gold])
        static let fold = Gradient(colors: [gold, rose, violet])
        static let shadow = Color.black.opacity(0.24)
        static let speck = Color.white
        static let selection = Color.black.opacity(0.74)
        static func ink(_ scene: BreakScene) -> Color { scene == .daylight ? plum : .white }
    }
}
