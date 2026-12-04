import SwiftUI
import AppKit
import Combine

// MARK: - Liquid Glass Intensity & System Accessibility Sync

public final class LiquidGlassIntensityManager: ObservableObject {
    public static let shared = LiquidGlassIntensityManager()

    private let defaults = UserDefaults.standard
    private let syncKey = "iris_liquidGlassSyncWithSystem"
    private let intensityKey = "iris_liquidGlassManualIntensity"

    @Published public var syncWithSystem: Bool {
        didSet { defaults.set(syncWithSystem, forKey: syncKey) }
    }

    @Published public var manualIntensity: Double {
        didSet { defaults.set(manualIntensity, forKey: intensityKey) }
    }

    @Published public private(set) var systemReduceTransparency: Bool = false
    @Published public private(set) var systemIncreaseContrast: Bool = false

    private init() {
        self.syncWithSystem = defaults.object(forKey: syncKey) != nil ? defaults.bool(forKey: syncKey) : true
        self.manualIntensity = defaults.object(forKey: intensityKey) != nil ? defaults.double(forKey: intensityKey) : 1.0

        updateFromSystem()

        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(handleDisplayOptionsChanged),
            name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
            object: nil
        )
    }

    @objc private func handleDisplayOptionsChanged() {
        DispatchQueue.main.async { [weak self] in
            self?.updateFromSystem()
        }
    }

    public func updateFromSystem() {
        self.systemReduceTransparency = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
        self.systemIncreaseContrast = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
    }

    public var isReduceTransparencyActive: Bool {
        syncWithSystem && (systemReduceTransparency || systemIncreaseContrast)
    }

    public var effectiveIntensity: Double {
        if isReduceTransparencyActive {
            return 0.15
        }
        return manualIntensity
    }
}

// MARK: - Official Apple Liquid Glass SDK Integration with Light & Dark Mode Adaptation

public struct LiquidGlassCard<Content: View, S: Shape>: View {
    @ObservedObject var glassManager = LiquidGlassIntensityManager.shared
    @Environment(\.accessibilityReduceTransparency) var envReduceTransparency
    @Environment(\.colorScheme) var colorScheme

    let shape: S
    let content: Content

    public init(shape: S, @ViewBuilder content: () -> Content) {
        self.shape = shape
        self.content = content()
    }

    public var body: some View {
        let reduceTransparency = glassManager.syncWithSystem ? (glassManager.systemReduceTransparency || envReduceTransparency) : false
        let isDark = colorScheme == .dark

        let adaptiveMaterialCard = content
            .background(
                ZStack {
                    shape.fill(.regularMaterial.opacity(glassManager.effectiveIntensity))
                    shape.fill(isDark ? Color(red: 0.13, green: 0.13, blue: 0.15).opacity(0.30) : Color.white.opacity(0.16))
                }
            )
            .overlay(
                shape.stroke(
                    isDark ? Color.white.opacity(0.18 * glassManager.effectiveIntensity) : Color.black.opacity(0.10 * glassManager.effectiveIntensity),
                    lineWidth: 1
                )
            )

        if reduceTransparency {
            // Accessible high-contrast solid surface adapted for Light/Dark mode
            content
                .background(
                    shape
                        .fill(Color(nsColor: .windowBackgroundColor))
                        .overlay(
                            shape.stroke(
                                isDark ? Color.white.opacity(0.35) : Color.black.opacity(0.2),
                                lineWidth: 1.5
                            )
                        )
                )
        } else {
            #if compiler(>=6.2)
            if #available(macOS 26.0, *) {
                // Apple Liquid Glass with balanced solidness and adaptive Light/Dark refractive tint
                let baseSolidness = isDark
                    ? Color(red: 0.13, green: 0.13, blue: 0.15).opacity(0.28 * glassManager.effectiveIntensity)
                    : Color.white.opacity(0.20 * glassManager.effectiveIntensity)
                let glassTint = isDark
                    ? Color.white.opacity(glassManager.effectiveIntensity * 0.15)
                    : Color.black.opacity(glassManager.effectiveIntensity * 0.05)

                content
                    .background(shape.fill(baseSolidness))
                    .glassEffect(.regular.tint(glassTint), in: shape)
                    .overlay(
                        shape.stroke(
                            isDark ? Color.white.opacity(0.18 * glassManager.effectiveIntensity) : Color.black.opacity(0.10 * glassManager.effectiveIntensity),
                            lineWidth: 1
                        )
                    )
            } else {
                adaptiveMaterialCard
            }
            #else
            adaptiveMaterialCard
            #endif
        }
    }
}

public struct LiquidGlassContainerView<Content: View>: View {
    @ObservedObject var glassManager = LiquidGlassIntensityManager.shared
    let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        #if compiler(>=6.2)
        if !glassManager.isReduceTransparencyActive, #available(macOS 26.0, *) {
            GlassEffectContainer {
                content
            }
        } else {
            content
        }
        #else
        content
        #endif
    }
}

extension View {
    @ViewBuilder
    public func liquidGlass<S: Shape>(in shape: S) -> some View {
        LiquidGlassCard(shape: shape) {
            self
        }
    }

    @ViewBuilder
    public func liquidGlassCapsule() -> some View {
        LiquidGlassCard(shape: Capsule()) {
            self
        }
    }

    @ViewBuilder
    public func liquidGlassRounded(cornerRadius: CGFloat = 18) -> some View {
        LiquidGlassCard(shape: RoundedRectangle(cornerRadius: cornerRadius)) {
            self
        }
    }
}
