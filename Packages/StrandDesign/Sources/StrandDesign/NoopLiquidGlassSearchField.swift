import SwiftUI

// MARK: - Native Liquid Glass search field
//
// Shared search chrome for every in-app filter/search bar. iOS 26 uses the platform
// `glassEffect` capsule; iOS 17-25 take the shared hand-drawn Liquid Glass backport
// when its Lab switch is on, else the solid elevated pill (not a hand-rolled blur
// stack). Liquid Glass is intentionally iOS-only — macOS stays on the standard surface.
// Clear control, magnifying-glass glyph, and accessibility
// wiring stay identical across call sites.

/// Full-width rounded search field with native Liquid Glass on iOS 26+.
public struct NoopLiquidGlassSearchField: View {
    @Binding private var text: String
    private let prompt: String
    private let accessibilityPrompt: String
    private var externalFocus: FocusState<Bool>.Binding?
    @FocusState private var internalFocus: Bool

    public init(text: Binding<String>,
                prompt: String,
                accessibilityLabel: String? = nil,
                isFocused: FocusState<Bool>.Binding? = nil) {
        self._text = text
        self.prompt = prompt
        self.accessibilityPrompt = accessibilityLabel ?? prompt
        self.externalFocus = isFocused
    }

    public var body: some View {
        HStack(spacing: NoopMetrics.space2) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(StrandPalette.textSecondary)
                .accessibilityHidden(true)
            TextField(prompt, text: $text)
                .textFieldStyle(.plain)
                .font(StrandFont.body)
                .foregroundStyle(StrandPalette.textPrimary)
                .focused(focusBinding)
                .submitLabel(.search)
                #if os(iOS)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                #endif
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(StrandPalette.textTertiary)
                        .frame(width: 28, height: 28)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Clear search"))
            }
        }
        .padding(.horizontal, NoopMetrics.space4)
        .padding(.vertical, NoopMetrics.space3)
        .nativeLiquidGlassSearchChrome()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(accessibilityPrompt))
    }

    private var focusBinding: FocusState<Bool>.Binding {
        externalFocus ?? $internalFocus
    }
}

public extension View {
    /// Capsule Liquid Glass search chrome. iOS 26 uses interactive `glassEffect`; iOS 17-25 use
    /// the hand-drawn backport when its Lab switch is on, else the shared elevated pill surface.
    /// Glass APIs stay behind `#if os(iOS)` so macOS (deployment 13) never type-checks or
    /// applies Liquid Glass.
    ///
    /// Honours Settings ▸ Accessibility ▸ Reduce Transparency by falling back to the same opaque pill
    /// the pre-26 path uses. `glassEffect` is real-time translucency and does not opt out of that
    /// setting on its own — which left the one chrome most likely to sit over busy content ignoring
    /// it. Routed through a modifier rather than an inline `if` because a `View` extension has no
    /// environment to read; `ReduceTransparencyAware` is the seam.
    func nativeLiquidGlassSearchChrome() -> some View {
        modifier(NoopSearchChrome())
    }

    /// Circular / capsule interactive Liquid Glass button chrome (Home header, live-workout controls,
    /// workout-selection close/chips). iOS 26 only; every other platform keeps the caller's
    /// `fallback` (standard material / press style) unchanged.
    @ViewBuilder
    func nativeLiquidGlassButtonChrome<Fallback: View>(
        controlSize: ControlSize = .small,
        capsule: Bool = false,
        @ViewBuilder fallback: () -> Fallback
    ) -> some View {
        #if os(iOS)
        if #available(iOS 26.0, *) {
            self
                .buttonStyle(.glass)
                .buttonBorderShape(capsule ? .capsule : .circle)
                .controlSize(controlSize)
        } else {
            fallback()
        }
        #else
        fallback()
        #endif
    }

    /// Interactive circular `glassEffect` finish layer (e.g. Home profile photo over glass).
    /// iOS 26 takes the real glass; iOS 17-25 take the shared hand-drawn backport when its
    /// Lab switch is on; macOS and an opted-out iOS stay as the caller drew them.
    func nativeLiquidGlassCircleFinish() -> some View {
        modifier(NoopCircleFinishChrome())
    }

    @ViewBuilder
    fileprivate func noopStandardSearchChrome() -> some View {
        self.background(
            NoopPanelSurface(cornerRadius: NoopVisualStyle.pillRadius, elevated: false)
        )
    }
}

/// The search field's chrome, as a modifier so it can read the environment.
///
/// One place decides between Liquid Glass and the opaque pill, for every search field in the app —
/// which is the point: a per-call-site `if reduceTransparency` is a rule that holds until the next
/// call site forgets it.
private struct NoopSearchChrome: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    /// The Lab switch, read reactively so a flip in Settings re-renders every search field.
    @AppStorage(NoopGlassBackport.defaultsKey) private var glassBackport = true

    @ViewBuilder
    func body(content: Content) -> some View {
        #if os(iOS)
        if #available(iOS 26.0, *), !reduceTransparency {
            content.glassEffect(.regular.interactive(), in: Capsule())
        } else if glassBackport, !reduceTransparency {
            // Liquid Glass, drawn by hand where the system has none (iOS 17-25).
            content.noopBackportedGlass(in: Capsule())
        } else {
            content.noopStandardSearchChrome()
        }
        #else
        content.noopStandardSearchChrome()
        #endif
    }
}

/// The circle finish's chrome, as a modifier so the Lab switch can be read reactively.
private struct NoopCircleFinishChrome: ViewModifier {
    @AppStorage(NoopGlassBackport.defaultsKey) private var glassBackport = true

    @ViewBuilder
    func body(content: Content) -> some View {
        #if os(iOS)
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular.interactive(), in: Circle())
        } else if glassBackport {
            content.noopBackportedGlass(in: Circle())
        } else {
            content
        }
        #else
        content
        #endif
    }
}
