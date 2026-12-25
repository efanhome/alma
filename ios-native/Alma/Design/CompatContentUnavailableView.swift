import SwiftUI
import Perception

/// iOS 13+ stand-in for SwiftUI's `ContentUnavailableView` (iOS 17+).
/// Kept visually plain: a centered label, optional description and optional actions.
struct CompatContentUnavailableView: View {
    private let label: AnyView
    private let detail: AnyView?
    private let actionButtons: AnyView?

    init<L: View>(@ViewBuilder label: () -> L) {
        self.label = AnyView(label())
        self.detail = nil
        self.actionButtons = nil
    }

    init<L: View, D: View>(@ViewBuilder label: () -> L, @ViewBuilder description: () -> D) {
        self.label = AnyView(label())
        self.detail = AnyView(description())
        self.actionButtons = nil
    }

    init<L: View, A: View>(@ViewBuilder label: () -> L, @ViewBuilder actions: () -> A) {
        self.label = AnyView(label())
        self.detail = nil
        self.actionButtons = AnyView(actions())
    }

    init<L: View, D: View, A: View>(
        @ViewBuilder label: () -> L,
        @ViewBuilder description: () -> D,
        @ViewBuilder actions: () -> A
    ) {
        self.label = AnyView(label())
        self.detail = AnyView(description())
        self.actionButtons = AnyView(actions())
    }

    init(_ title: String, systemImage: String, description: Text? = nil) {
        self.label = AnyView(Label(title, systemImage: systemImage))
        self.detail = description.map { AnyView($0) }
        self.actionButtons = nil
    }

    init(_ title: LocalizedStringKey, systemImage: String, description: Text? = nil) {
        self.label = AnyView(Label(title, systemImage: systemImage))
        self.detail = description.map { AnyView($0) }
        self.actionButtons = nil
    }

    static func search(text: String) -> CompatContentUnavailableView {
        CompatContentUnavailableView {
            Label("No results for \"\(text)\"", systemImage: "magnifyingglass")
        }
    }

    var _observedBody: some View {
        VStack(spacing: 16) {
            label
                .font(.title3.weight(.semibold))
                .multilineTextAlignment(.center)
            if let detail {
                detail
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            if let actionButtons {
                actionButtons
                    .padding(.top, 4)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }

    var body: some View { WithPerceptionTracking { _observedBody } }
    
}
