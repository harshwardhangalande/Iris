import AppKit
import SwiftUI

// MARK: - Onboarding Asset Loader (App Icon & Real Finder Menu Bar Screenshot)
public enum OnboardingResourceLoader {
    public static func appIconImage() -> NSImage? {
        if let appIcon = NSImage(named: NSImage.applicationIconName),
           Bundle.main.bundleURL.pathExtension == "app" {
            return appIcon
        }

        let candidates: [URL?] = [
            Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
            Bundle.main.url(forResource: "AppIcon", withExtension: "icns", subdirectory: "Iris_Iris.bundle/Contents/Resources/Resources"),
            Bundle.main.url(forResource: "AppIcon", withExtension: "icns", subdirectory: "Iris_Iris.bundle/Contents/Resources"),
            Bundle.module.url(forResource: "AppIcon", withExtension: "icns", subdirectory: "Resources"),
            Bundle.module.url(forResource: "AppIcon", withExtension: "icns")
        ]
        for case let url? in candidates where FileManager.default.fileExists(atPath: url.path) {
            if let img = NSImage(contentsOf: url) {
                return img
            }
        }

        #if DEBUG
        let debugPaths = ["Sources/Iris/Resources/AppIcon.icns", "Resources/AppIcon.icns"]
        for path in debugPaths where FileManager.default.fileExists(atPath: path) {
            if let img = NSImage(contentsOfFile: path) {
                return img
            }
        }
        #endif

        return NSImage(named: NSImage.applicationIconName)
    }

    public static func finderMenuBarImage() -> NSImage? {
        let candidates: [URL?] = [
            Bundle.main.resourceURL?.appendingPathComponent("Iris_Iris.bundle/Contents/Resources/Resources/Onboarding/finder_menubar.png"),
            Bundle.main.resourceURL?.appendingPathComponent("Iris_Iris.bundle/Contents/Resources/Onboarding/finder_menubar.png"),
            Bundle.module.url(forResource: "finder_menubar", withExtension: "png", subdirectory: "Resources/Onboarding"),
            Bundle.module.url(forResource: "finder_menubar", withExtension: "png", subdirectory: "Onboarding")
        ]
        for case let url? in candidates where FileManager.default.fileExists(atPath: url.path) {
            if let img = NSImage(contentsOf: url) {
                return img
            }
        }

        #if DEBUG
        let debugPaths = [
            "Sources/Iris/Resources/Onboarding/finder_menubar.png",
            "Resources/Onboarding/finder_menubar.png"
        ]
        for path in debugPaths where FileManager.default.fileExists(atPath: path) {
            if let img = NSImage(contentsOfFile: path) {
                return img
            }
        }
        #endif

        return nil
    }
}

public struct OnboardingAppLogoView: View {
    let size: CGFloat
    let cornerRadius: CGFloat
    let palette: IrisThemePalette

    public init(size: CGFloat, cornerRadius: CGFloat? = nil, palette: IrisThemePalette) {
        self.size = size
        self.cornerRadius = cornerRadius ?? (size * 0.22)
        self.palette = palette
    }

    public var body: some View {
        Group {
            if let nsImg = OnboardingResourceLoader.appIconImage() {
                Image(nsImage: nsImg)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .frame(width: size * 1.16, height: size * 1.16)
            } else {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(palette.darkSurface)
                    .frame(width: size, height: size)
                    .overlay(
                        Image(systemName: "eye.circle.fill")
                            .font(.system(size: size * 0.52, weight: .bold))
                            .foregroundColor(palette.primary)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.18), lineWidth: max(0.6, size * 0.012))
                    )
            }
        }
    }
}

// MARK: - Staggered Blur-to-Sharp Line Reveal Modifier
struct OnboardingStaggerRevealModifier: ViewModifier {
    let appeared: Bool
    let order: Int
    let reduceMotion: Bool

    func body(content: Content) -> some View {
        let delay = reduceMotion ? 0.0 : Double(order) * OnboardingMotionTokens.staggerInterval
        content
            .opacity(appeared ? 1.0 : 0.0)
            .offset(y: (appeared || reduceMotion) ? 0.0 : 10.0)
            .blur(radius: (appeared || reduceMotion) ? 0.0 : 3.0)
            .animation(
                OnboardingMotionTokens.transition(OnboardingMotionTokens.staggerReveal, reduceMotion: reduceMotion)
                    .delay(delay),
                value: appeared
            )
    }
}

public extension View {
    func onboardingStaggerReveal(appeared: Bool, order: Int, reduceMotion: Bool) -> some View {
        modifier(OnboardingStaggerRevealModifier(appeared: appeared, order: order, reduceMotion: reduceMotion))
    }
}

// MARK: - Organic Animated Eyelid Aperture Clip Shape
struct IrisEyelidApertureShape: Shape {
    /// 0.0 = closed line, 1.0 = open calm eye
    var openness: CGFloat

    var animatableData: CGFloat {
        get { openness }
        set { openness = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let midY = rect.midY
        let clamped = max(0.02, min(1.12, openness))
        // Note: quadratic Bezier midpoint sits at 0.5 * control offset, so 0.84 gives ~42% vertical lift per lid.
        let halfLift = (rect.height * 0.84) * clamped

        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: midY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: midY),
            control: CGPoint(x: rect.midX, y: midY - halfLift)
        )
        path.addQuadCurve(
            to: CGPoint(x: rect.minX, y: midY),
            control: CGPoint(x: rect.midX, y: midY + halfLift)
        )
        path.closeSubpath()
        return path
    }
}
