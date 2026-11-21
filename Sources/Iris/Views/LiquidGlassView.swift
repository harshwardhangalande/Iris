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

        // Listen for live system changes in macOS System Settings -> Accessibility -> Display
        NotificationCenter.default.addObserver(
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

// MARK: - Official Apple Liquid Glass SDK Integration

public struct LiquidGlassCard<Content: View, S: Shape>: View {
    @ObservedObject var glassManager = LiquidGlassIntensityManager.shared
    @Environment(\.accessibilityReduceTransparency) var envReduceTransparency

    let shape: S
    let content: Content

    public init(shape: S, @ViewBuilder content: () -> Content) {
        self.shape = shape
        self.content = content()
    }

    public var body: some View {
        let reduceTransparency = glassManager.syncWithSystem ? (glassManager.systemReduceTransparency || envReduceTransparency) : false

        if reduceTransparency {
            // High-contrast, opaque accessible surface syncing with system setting
            content
                .background(
                    shape
                        .fill(Color(nsColor: .windowBackgroundColor).opacity(0.96))
                        .overlay(shape.stroke(Color.white.opacity(0.35), lineWidth: 1.5))
                )
        } else if #available(macOS 26.0, *) {
            // Native Apple Liquid Glass SDK with dynamic intensity
            content
                .glassEffect(.regular.interactive().tint(Color.white.opacity(glassManager.effectiveIntensity * 0.18)), in: shape)
        } else {
            content
                .background(
                    shape
                        .fill(.ultraThinMaterial.opacity(glassManager.effectiveIntensity))
                        .overlay(shape.stroke(Color.white.opacity(0.18 * glassManager.effectiveIntensity), lineWidth: 1))
                )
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
        if !glassManager.isReduceTransparencyActive, #available(macOS 26.0, *) {
            GlassEffectContainer {
                content
            }
        } else {
            content
        }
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
