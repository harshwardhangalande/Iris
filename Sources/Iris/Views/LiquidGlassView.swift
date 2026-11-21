import SwiftUI

// MARK: - Official Apple Liquid Glass SDK Integration

public struct LiquidGlassCard<Content: View, S: Shape>: View {
    let shape: S
    let content: Content

    public init(shape: S, @ViewBuilder content: () -> Content) {
        self.shape = shape
        self.content = content()
    }

    public var body: some View {
        if #available(macOS 26.0, *) {
            content
                .glassEffect(in: shape)
        } else {
            content
                .background(
                    shape
                        .fill(.ultraThinMaterial)
                        .overlay(shape.stroke(Color.white.opacity(0.18), lineWidth: 1))
                )
        }
    }
}

public struct LiquidGlassContainerView<Content: View>: View {
    let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        if #available(macOS 26.0, *) {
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
        if #available(macOS 26.0, *) {
            self.glassEffect(in: .capsule)
        } else {
            self.background(
                Capsule()
                    .fill(Color.white.opacity(0.15))
                    .overlay(Capsule().stroke(Color.white.opacity(0.2), lineWidth: 1))
            )
        }
    }

    @ViewBuilder
    public func liquidGlassRounded(cornerRadius: CGFloat = 18) -> some View {
        if #available(macOS 26.0, *) {
            self.glassEffect(in: .rect(cornerRadius: cornerRadius))
        } else {
            self.background(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(.ultraThinMaterial)
                    .overlay(RoundedRectangle(cornerRadius: cornerRadius).stroke(Color.white.opacity(0.18), lineWidth: 1))
            )
        }
    }
}
