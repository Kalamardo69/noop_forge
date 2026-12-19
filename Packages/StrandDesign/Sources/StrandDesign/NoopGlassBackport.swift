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

// MARK: - Tab bar backport (iOS 17-25)

/// One tab of the backported bar: the tag the shell selects, the localized title and the symbol the
/// strip shows. The same keys the native `.tabItem` labels use, so no new strings exist.
public struct NoopGlassTabBarItem: Identifiable {
    public let tag: Int
    public let title: LocalizedStringKey
    public let symbol: String

    public init(tag: Int, title: LocalizedStringKey, symbol: String) {
        self.tag = tag
        self.title = title
        self.symbol = symbol
    }

    public var id: Int { tag }
}

/// The floating glass tab bar the iOS shell draws in place of the flat system strip on iOS 17-25
/// while the Liquid Glass backport is on: the same slab look the other floating chrome got — one
/// material blur over whatever scrolled underneath, lit top rim, lens, hairline, soft shadow —
/// with the platform bar's own items, layout and re-tap behaviour (the shell hands over the very
/// selection `Binding` the system bar read, so pop-to-root, refresh and scroll-to-top all keep
/// working untouched).
///
/// The shell hides the system strip itself (`toolbar(.hidden, for: .tabBar)`) and owns the iOS 26
/// and Reduce Transparency stand-downs; this view only draws.
///
/// Analysis migration required: no. Navigation stays the shell's: this view renders the state it
/// is handed and routes taps through the binding it is given.
public struct NoopGlassTabBar: View {
    let items: [NoopGlassTabBarItem]
    @Binding private var selection: Int
    let tint: Color
    /// The forge design fills a tab's symbol while that tab is open (what `forgeTabLabel` did for
    /// the native bar); the classic design keeps the icons it always showed.
    let fillsOnSelect: Bool

    /// The slab's height, riding Dynamic Type the way the platform bar's does. Tall enough to clear
    /// the floating session mini bar's 58pt anchor above the home-indicator line.
    @ScaledMetric(relativeTo: .caption2) private var slabHeight: CGFloat = 54
    @ScaledMetric(relativeTo: .body) private var symbolSize: CGFloat = 19

    public init(items: [NoopGlassTabBarItem], selection: Binding<Int>, tint: Color, fillsOnSelect: Bool) {
        self.items = items
        self._selection = selection
        self.tint = tint
        self.fillsOnSelect = fillsOnSelect
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(items) { item in
                tab(item)
            }
        }
        .frame(height: slabHeight)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 12)
        .noopBackportedGlass(in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        // The shell's crossfade timing (README §Motion), so the tint swap reads as one motion.
        .animation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.24), value: selection)
    }

    /// One item: symbol over caption, the platform stack, tinted while open and secondary at rest,
    /// with a full-height hit target so the tap zones match the strip it replaces.
    private func tab(_ item: NoopGlassTabBarItem) -> some View {
        let open = selection == item.tag
        return Button {
            selection = item.tag
        } label: {
            VStack(spacing: 2) {
                Image(systemName: item.symbol)
                    .font(.system(size: symbolSize, weight: .medium))
                Text(item.title)
                    .font(.caption2)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .frame(height: slabHeight)
            .foregroundStyle(open ? tint : Color.secondary)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .environment(\.symbolVariants, open && fillsOnSelect ? .fill : .none)
        .accessibilityLabel(Text(item.title))
        .accessibilityAddTraits(open ? .isSelected : [])
    }
}
