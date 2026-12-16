import SwiftUI
import Foundation

// MARK: - Liquid Glass backport (iOS 17-25)
//
// One shared, hand-tuned stand-in for the real iOS 26 `glassEffect`: the SAME one material
// blur the plain frost fallback already paid for, plus three cheap gradient layers — a lit
// top rim, a faint lens entering from the top-left, a hairline that is bright where the
// light lands — and a soft drop shadow, so a floating surface reads as a piece of glass
// rather than a region of frost. The real API stays in place on iOS 26; this is only what
// renders when the system has no glass to draw (the app's deployment floor is iOS 17).
// macOS and watchOS keep the caller's own surface: Liquid Glass is deliberately iOS-only.
//
// Cost: no second blur pass, no animation clocks, no extra offscreen layers beyond the
// material the fallback already drew — so a screen full of glass costs the same as before.

/// The Settings ▸ Lab switch, shared by name with the app's toggle row. The package renders
/// inside the app's process, so `UserDefaults.standard` IS the app's own defaults store.
/// Default ON below iOS 26: the point of the switch is to opt out.
public enum NoopGlassBackport {
    public static let defaultsKey = "noop.lab.liquidGlassBackport"
}

/// The Liquid Glass emulation itself. Callers stay responsible for Reduce Transparency and
/// for the iOS 26 native path — this is what `#available` branches fall to below 26.
public struct NoopBackportedGlassModifier<S: Shape>: ViewModifier {
    let shape: S
    @Environment(\.colorScheme) private var colorScheme

    public init(shape: S) {
        self.shape = shape
    }

    public func body(content: Content) -> some View {
        #if os(iOS)
        let light = colorScheme == .light
        return content
            .background(.ultraThinMaterial, in: shape)
            // The lit rim: iOS 26 glass catches the light along its top edge and returns a
            // faint bounce at the bottom of the lens.
            .overlay(
                shape.fill(
                    LinearGradient(stops: [
                        .init(color: .white.opacity(light ? 0.32 : 0.17), location: 0.00),
                        .init(color: .white.opacity(light ? 0.07 : 0.04), location: 0.38),
                        .init(color: .white.opacity(0.00), location: 0.58),
                        .init(color: .white.opacity(light ? 0.06 : 0.08), location: 1.00),
                    ], startPoint: .top, endPoint: .bottom)
                )
                .allowsHitTesting(false)
            )
            // The lens: light enters from the upper-left and fades toward the middle, the
            // way a real glass lens reads even over a busy backdrop.
            .overlay(
                shape.fill(
                    LinearGradient(stops: [
                        .init(color: .white.opacity(light ? 0.10 : 0.06), location: 0.00),
                        .init(color: .white.opacity(0.00), location: 0.60),
                    ], startPoint: UnitPoint(x: 0.12, y: 0.0), endPoint: UnitPoint(x: 0.55, y: 0.6))
                )
                .allowsHitTesting(false)
            )
            // The hairline: bright where the light lands (top), quiet at the sides, a soft
            // return at the bottom — the edge that makes the pane read as a solid.
            .overlay(
                shape.stroke(
                    LinearGradient(stops: [
                        .init(color: .white.opacity(light ? 0.50 : 0.32), location: 0.00),
                        .init(color: .white.opacity(light ? 0.12 : 0.08), location: 0.55),
                        .init(color: .white.opacity(light ? 0.24 : 0.15), location: 1.00),
                    ], startPoint: .top, endPoint: .bottom),
                    lineWidth: 0.8
                )
                .allowsHitTesting(false)
            )
            // Floating glass throws a soft, close shadow.
            .shadow(color: .black.opacity(light ? 0.15 : 0.28), radius: light ? 6 : 7, x: 0, y: 3)
        #else
        content
        #endif
    }
}

public extension View {
    /// Liquid Glass, drawn by hand: material + lit rim + lens + hairline + soft shadow, in
    /// any shape. What the iOS 26 `glassEffect` branches fall to on iOS 17-25.
    func noopBackportedGlass<S: Shape>(in shape: S) -> some View {
        modifier(NoopBackportedGlassModifier(shape: shape))
    }
}
