import SwiftUI
import Perception

// Shared shims for SwiftUI/UIKit APIs introduced after iOS 16.2.
// On newer systems the native API runs unchanged; below its minimum OS the
// fallback keeps layout and behavior functional while dropping only polish.

private struct CompatOnChangeModifier<V: Equatable>: ViewModifier {
    let value: V
    let initial: Bool
    let action: (V, V) -> Void

    @State private var previous: V
    @State private var firedInitial = false

    init(value: V, initial: Bool, action: @escaping (V, V) -> Void) {
        self.value = value
        self.initial = initial
        self.action = action
        _previous = State(initialValue: value)
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: value) { newValue in
                let old = previous
                previous = newValue
                if initial, !firedInitial {
                    firedInitial = true
                }
                action(old, newValue)
            }
            .onAppear {
                if initial, !firedInitial {
                    firedInitial = true
                    previous = value
                    action(value, value)
                }
            }
    }
}

extension View {
    /// Replacement for iOS 17 `onChange(of:initial:_:)` (always passes old, new).
    /// Delegates to native `onChange(of:initial:_:)` on iOS 17+ to preserve exact timing.
    @ViewBuilder
    func onChangeCompat<V: Equatable>(of value: V, initial: Bool = false, _ action: @escaping (V, V) -> Void) -> some View {
        if #available(iOS 17.0, *) {
            self.onChange(of: value, initial: initial, action)
        } else {
            modifier(CompatOnChangeModifier(value: value, initial: initial, action: action))
        }
    }

    /// Fallback for the iOS 17 `.contentTransition(.symbolEffect(.replace))` overload.
    @ViewBuilder
    func compatSymbolReplaceTransition() -> some View {
        if #available(iOS 17.0, *) { self.contentTransition(.symbolEffect(.replace)) } else { self }
    }

    @ViewBuilder
    func compatBlurReplaceTransition() -> some View {
        if #available(iOS 17.0, *) { self.transition(.blurReplace) } else { self.transition(.opacity) }
    }

    @ViewBuilder
    func compatSymbolPulse(isActive: Bool) -> some View {
        if #available(iOS 17.0, *) { self.symbolEffect(.pulse, isActive: isActive) } else { self }
    }

    @ViewBuilder
    func compatSymbolVariableColor() -> some View {
        if #available(iOS 17.0, *) { self.symbolEffect(.variableColor.iterative, options: .nonRepeating) } else { self }
    }

    @ViewBuilder
    func compatSensorySelection<T: Equatable>(trigger value: T) -> some View {
        if #available(iOS 17.0, *) {
            self.sensoryFeedback(.selection, trigger: value)
        } else {
            self.onChange(of: value) { _ in UISelectionFeedbackGenerator().selectionChanged() }
        }
    }

    @ViewBuilder
    func compatSensorySelectionWhenNonNil<T: Equatable>(trigger value: T?) -> some View {
        if #available(iOS 17.0, *) {
            self.sensoryFeedback(.selection, trigger: value) { _, new in new != nil }
        } else {
            self.onChange(of: value) { new in if new != nil { UISelectionFeedbackGenerator().selectionChanged() } }
        }
    }

    @ViewBuilder
    func compatScrollBounceBehavior(axes: Axis.Set = .vertical) -> some View {
        if #available(iOS 16.4, *) { self.scrollBounceBehavior(.basedOnSize, axes: axes) } else { self }
    }

    @ViewBuilder
    func compatPresentationBackground<S: ShapeStyle>(_ style: S) -> some View {
        if #available(iOS 16.4, *) {
            self.presentationBackground(style)
        } else if let color = style as? Color, color == .clear {
            self.background(CompatClearPresentationBackground())
        } else {
            self.background(style)
        }
    }

    @ViewBuilder
    func compatPresentationCompactPopover() -> some View {
        if #available(iOS 16.4, *) { self.presentationCompactAdaptation(.popover) } else { self }
    }

    @ViewBuilder
    func compatPresentationContentInteractionResizes() -> some View {
        if #available(iOS 16.4, *) { self.presentationContentInteraction(.resizes) } else { self }
    }

    @ViewBuilder
    func compatContentMargins(_ edges: Edge.Set, _ length: CGFloat?) -> some View {
        if #available(iOS 17.0, *) {
            self.contentMargins(edges, length, for: .scrollContent)
        } else {
            // Avoid falling back to `.padding` on `List`, which double-insets
            // `.insetGrouped`/`.sidebar` styles and clips scrolled content.
            self
        }
    }

    @ViewBuilder
    func compatListSectionSpacingPoints(_ points: CGFloat?) -> some View {
        if #available(iOS 17.0, *) { self.listSectionSpacing(points ?? 0) } else { self }
    }

    @ViewBuilder
    func compatListSectionSpacingCompact(_ compact: Bool) -> some View {
        if #available(iOS 17.0, *) { self.listSectionSpacing(compact ? .compact : .default) } else { self }
    }

    @ViewBuilder
    func compatScrollClipDisabled() -> some View {
        if #available(iOS 17.0, *) { self.scrollClipDisabled() } else { self }
    }

    // Keep all four `.safeAreaInset` wrappers unconditionally in place on < iOS 17
    // so dynamic `length` (e.g. crossing 0 on keyboard dock/undock) or `edges` never
    // flips `_ConditionalContent` structural identity and tears down the wrapped subtree.
    @ViewBuilder
    func compatSafeAreaPadding(_ edges: Edge.Set, _ length: CGFloat = 0) -> some View {
        if #available(iOS 17.0, *) {
            self.safeAreaPadding(edges, length)
        } else {
            self
                .safeAreaInset(edge: .top, spacing: 0) {
                    if edges.contains(.top), length > 0 {
                        Color.clear.frame(height: length).allowsHitTesting(false)
                    }
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if edges.contains(.bottom), length > 0 {
                        Color.clear.frame(height: length).allowsHitTesting(false)
                    }
                }
                .safeAreaInset(edge: .leading, spacing: 0) {
                    if edges.contains(.leading), length > 0 {
                        Color.clear.frame(width: length).allowsHitTesting(false)
                    }
                }
                .safeAreaInset(edge: .trailing, spacing: 0) {
                    if edges.contains(.trailing), length > 0 {
                        Color.clear.frame(width: length).allowsHitTesting(false)
                    }
                }
        }
    }

    @ViewBuilder
    func compatHoverEffectDisabled() -> some View {
        if #available(iOS 17.0, *) { self.hoverEffectDisabled() } else { self }
    }

    @ViewBuilder
    func compatCompactMenuControlGroup() -> some View {
        if #available(iOS 16.4, *) { self.controlGroupStyle(.compactMenu) } else { self }
    }

    @ViewBuilder
    func compatPaletteControlGroup() -> some View {
        if #available(iOS 17.0, *) { self.controlGroupStyle(.palette) } else { self }
    }

    @ViewBuilder
    func compatMenuActionDismissDisabled() -> some View {
        if #available(iOS 16.4, *) { self.menuActionDismissBehavior(.disabled) } else { self }
    }

    @ViewBuilder
    func compatButtonRepeatEnabled() -> some View {
        if #available(iOS 17.0, *) { self.buttonRepeatBehavior(.enabled) } else { self }
    }

    @ViewBuilder
    func compatDefaultScrollAnchorBottom() -> some View {
        if #available(iOS 17.0, *) { self.defaultScrollAnchor(.bottom) } else { self }
    }
}


private struct CompatSensoryWarningModifier<T: Equatable>: ViewModifier {
    let trigger: T
    let warn: (T, T) -> Bool
    @State private var previous: T

    init(trigger: T, warn: @escaping (T, T) -> Bool) {
        self.trigger = trigger
        self.warn = warn
        _previous = State(initialValue: trigger)
    }

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.sensoryFeedback(trigger: trigger) { old, new in
                warn(old, new) ? .warning : nil
            }
        } else {
            content.onChange(of: trigger) { newValue in
                let old = previous
                previous = newValue
                if warn(old, newValue) {
                    UINotificationFeedbackGenerator().notificationOccurred(.warning)
                }
            }
        }
    }
}

extension View {
    @ViewBuilder
    func compatSensoryWarningFeedback<T: Equatable>(trigger value: T, warn: @escaping (T, T) -> Bool) -> some View {
        modifier(CompatSensoryWarningModifier(trigger: value, warn: warn))
    }

    @ViewBuilder
    func compatDefaultScrollAnchorBottomLeading() -> some View {
        if #available(iOS 17.0, *) { self.defaultScrollAnchor(.bottomLeading) } else { self }
    }

    @ViewBuilder
    func compatEscapeKey(_ action: @escaping () -> Void) -> some View {
        if #available(iOS 17.0, *) {
            self.onKeyPress(.escape) {
                action()
                return .handled
            }
        } else {
            self
        }
    }
}

extension View {
    @ViewBuilder
    func compatKeyPressListNavigation(move: @escaping (Int) -> Void, close: @escaping () -> Void) -> some View {
        if #available(iOS 17.0, *) {
            self.onKeyPress(.downArrow) { move(1); return .handled }
                .onKeyPress(.upArrow) { move(-1); return .handled }
                .onKeyPress(.escape) { close(); return .handled }
        } else {
            self
        }
    }
}

extension View {
    @ViewBuilder
    func compatSelectionDisabled(_ disabled: Bool) -> some View {
        if #available(iOS 17.0, *) { self.selectionDisabled(disabled) } else { self }
    }

    @ViewBuilder
    func compatToolbarRemovingSidebarToggle(_ remove: Bool) -> some View {
        if #available(iOS 17.0, *) {
            self.toolbar(removing: remove ? .sidebarToggle : nil)
        } else {
            self
        }
    }

    @ViewBuilder
    func compatCircleButtonBorderShape() -> some View {
        if #available(iOS 17.0, *) { self.buttonBorderShape(.circle) } else { self.buttonBorderShape(.capsule) }
    }
}

struct CompatPinchGestureModifier: ViewModifier {
    let pinching: GestureState<Bool>
    let onMagnification: (CGFloat) -> Void

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.gesture(
                MagnifyGesture()
                    .updating(pinching) { _, on, _ in on = true }
                    .onChanged { value in onMagnification(value.magnification) }
            )
        } else {
            content.gesture(
                MagnificationGesture()
                    .updating(pinching) { _, on, _ in on = true }
                    .onChanged { value in onMagnification(value) }
            )
        }
    }
}

extension View {
    @ViewBuilder
    func compatPresentationBackgroundView<V: View>(@ViewBuilder _ content: @escaping () -> V) -> some View {
        if #available(iOS 16.4, *) {
            self.presentationBackground(alignment: .center, content: content)
        } else {
            self.background { content() }
        }
    }
}

/// Clears the hosting controller's background for `.fullScreenCover` / `.sheet`
/// on iOS 16.2–16.3 where `presentationBackground(.clear)` is unavailable.
///
/// Note: `.fullScreenCover` on iOS 16.x uses `UIModalPresentationFullScreen`,
/// which removes the presenting view from the window once the transition ends,
/// so clearing the hosting view only exposes the window backdrop rather than
/// true live see-through (which would require a `.overFullScreen` UIKit bridge).
private struct CompatClearPresentationBackground: UIViewRepresentable {
    func makeUIView(context: Context) -> ClearView { ClearView() }
    func updateUIView(_ uiView: ClearView, context: Context) { uiView.clearHostingBackground() }

    final class ClearView: UIView {
        override func didMoveToWindow() {
            super.didMoveToWindow()
            clearHostingBackground()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            clearHostingBackground()
        }

        func clearHostingBackground() {
            backgroundColor = .clear
            var current = superview
            while let view = current {
                view.backgroundColor = .clear
                if view.next is UIViewController {
                    break
                }
                current = view.superview
            }
        }
    }
}

/// `UIBarButtonItem.frame(in:)` is iOS 17+; custom views still give a real frame on iOS 16.
@MainActor func compatBarButtonFrame(_ item: UIBarButtonItem, in bar: UIView) -> CGRect? {
    if #available(iOS 17.0, *) {
        return item.frame(in: bar)
    }
    if let custom = item.customView {
        return custom.convert(custom.bounds, to: bar)
    }
    return nil
}

/// `withAnimation` completion variant is iOS 17+.
@MainActor
func withCompatAnimation(
    _ animation: Animation,
    duration: Double,
    delay: Double = 0,
    _ body: @escaping () -> Void,
    completion: @escaping () -> Void
) {
    if #available(iOS 17.0, *) {
        withAnimation(animation, completionCriteria: .logicallyComplete, body, completion: completion)
    } else {
        withAnimation(animation, body)
        DispatchQueue.main.asyncAfter(deadline: .now() + duration + delay) { completion() }
    }
}


// AttributeGraph evaluates Binding.get and representable updates outside a
// view's WithPerceptionTracking scope; silence Perception's Debug-only check
// there without changing tracking or refresh behavior.
func _perceptionUnscanned<T>(_ body: () -> T) -> T {
    _PerceptionLocals.$skipPerceptionChecking.withValue(true, operation: body)
}
