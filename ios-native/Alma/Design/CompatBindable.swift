import SwiftUI

/// Cross-version replacement for `@Bindable` on Perceptible models:
/// Perception's `Bindable` is obsoleted on iOS 17 while SwiftUI's requires iOS 17+.
/// Holding a reference to a class model and deriving `Binding` from key paths
/// works on both, and `model` property access is tracked by the respective observation system.
@dynamicMemberLookup
@propertyWrapper
struct CompatBindable<Value: AnyObject> {
    private let model: Value

    init(wrappedValue: Value) {
        self.model = wrappedValue
    }

    var wrappedValue: Value {
        get { model }
        nonmutating set {}
    }

    var projectedValue: CompatBindable<Value> { self }

    subscript<Subject>(dynamicMember keyPath: ReferenceWritableKeyPath<Value, Subject>) -> Binding<Subject> {
        let target = model
        return Binding(
            get: { _perceptionUnscanned { target[keyPath: keyPath] } },
            set: { newValue in target[keyPath: keyPath] = newValue }
        )
    }
}
