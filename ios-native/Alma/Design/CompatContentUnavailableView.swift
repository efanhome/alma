import SwiftUI
import Perception

/// Cross-version wrapper for SwiftUI's `ContentUnavailableView`:
/// delegates to native `ContentUnavailableView` on iOS 17+, and renders a matching
/// vertically stacked icon/title/description/actions layout on iOS 16.x.
struct CompatContentUnavailableView: View {
    private enum ContentKind {
        case custom(label: AnyView, detail: AnyView?, actions: AnyView?)
        case string(title: String, systemImage: String, description: Text?)
        case localized(title: LocalizedStringKey, systemImage: String, description: Text?)
        case search(text: String)
    }

    private let kind: ContentKind

    init<L: View>(@ViewBuilder label: () -> L) {
        self.kind = .custom(label: AnyView(label()), detail: nil, actions: nil)
    }

    init<L: View, D: View>(@ViewBuilder label: () -> L, @ViewBuilder description: () -> D) {
        self.kind = .custom(label: AnyView(label()), detail: AnyView(description()), actions: nil)
    }

    init<L: View, A: View>(@ViewBuilder label: () -> L, @ViewBuilder actions: () -> A) {
        self.kind = .custom(label: AnyView(label()), detail: nil, actions: AnyView(actions()))
    }

    init<L: View, D: View, A: View>(
        @ViewBuilder label: () -> L,
        @ViewBuilder description: () -> D,
        @ViewBuilder actions: () -> A
    ) {
        self.kind = .custom(label: AnyView(label()), detail: AnyView(description()), actions: AnyView(actions()))
    }

    init(_ title: String, systemImage: String, description: Text? = nil) {
        self.kind = .string(title: title, systemImage: systemImage, description: description)
    }

    init(_ title: LocalizedStringKey, systemImage: String, description: Text? = nil) {
        self.kind = .localized(title: title, systemImage: systemImage, description: description)
    }

    static func search(text: String) -> CompatContentUnavailableView {
        CompatContentUnavailableView(kind: .search(text: text))
    }

    private init(kind: ContentKind) {
        self.kind = kind
    }

    @ViewBuilder
    var _observedBody: some View {
        if #available(iOS 17.0, *) {
            switch kind {
            case let .custom(label, detail, actions):
                switch (detail, actions) {
                case (nil, nil):
                    ContentUnavailableView { label }
                case (let d?, nil):
                    ContentUnavailableView { label } description: { d }
                case (nil, let a?):
                    ContentUnavailableView { label } description: { EmptyView() } actions: { a }
                case (let d?, let a?):
                    ContentUnavailableView { label } description: { d } actions: { a }
                }
            case let .string(title, systemImage, description):
                ContentUnavailableView(title, systemImage: systemImage, description: description)
            case let .localized(title, systemImage, description):
                ContentUnavailableView(title, systemImage: systemImage, description: description)
            case let .search(text):
                ContentUnavailableView.search(text: text)
            }
        } else {
            legacyBody
        }
    }

    @ViewBuilder
    private var legacyBody: some View {
        VStack(spacing: 12) {
            switch kind {
            case let .custom(label, detail, actions):
                label
                    .labelStyle(CompatUnavailableLabelStyle())
                    .multilineTextAlignment(.center)
                if let detail {
                    detail
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                if let actions {
                    actions
                        .padding(.top, 4)
                }
            case let .string(title, systemImage, description):
                Label(title, systemImage: systemImage)
                    .labelStyle(CompatUnavailableLabelStyle())
                    .multilineTextAlignment(.center)
                if let description {
                    description
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            case let .localized(title, systemImage, description):
                Label(title, systemImage: systemImage)
                    .labelStyle(CompatUnavailableLabelStyle())
                    .multilineTextAlignment(.center)
                if let description {
                    description
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            case let .search(text):
                Label("No Results for \"\(text)\"", systemImage: "magnifyingglass")
                    .labelStyle(CompatUnavailableLabelStyle())
                    .multilineTextAlignment(.center)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }

    var body: some View { WithPerceptionTracking { _observedBody } }
}

private struct CompatUnavailableLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(spacing: 10) {
            configuration.icon
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
            configuration.title
                .font(.title3.weight(.semibold))
        }
    }
}
