import SwiftUI

/// Cross-version replacement for `@Bindable` on Perceptible models:
/// Perception's `Bindable` is obsoleted on iOS 17 while SwiftUI's requires iOS 17+.
/// Holding a reference to a class model and deriving `Binding` from key paths
/// works on both, and `model` property access is tracked by the respective observation system.
@dynamicMemberLookup
@propertyWrapper
struct CompatBindable<Value: AnyObject> {
    private var model: Value

    init(wrappedValue: Value) {
        self.model = wrappedValue
    }

    var wrappedValue: Value {
        get { model }
        set { model = newValue }
    }

    var projectedValue: CompatBindable<Value> { self }

    subscript<Subject>(dynamicMember keyPath: ReferenceWritableKeyPath<Value, Subject>) -> Binding<Subject> {
        nonisolated(unsafe) let target = model
        nonisolated(unsafe) let kp = keyPath
        // On iOS 16, PerceptionRegistrar only registers accesses inside WithPerceptionTracking.body,
        // while SwiftUI evaluates Binding.get later in AttributeGraph outside that scope. Touch the
        // property synchronously here so mutations invalidate WithPerceptionTracking on iOS 16.x.
        if #unavailable(iOS 17.0) {
            _ = target[keyPath: kp]
        }
        return Binding(
            get: { _perceptionUnscanned { target[keyPath: kp] } },
            set: { newValue in target[keyPath: kp] = newValue }
        )
    }
}

/// Creates a `Binding` whose `get` reads `@Perceptible` state safely on both
/// iOS 16.x (registers dependencies synchronously inside `WithPerceptionTracking`)
/// and iOS 17+ (native `Observation` tracks reads inside `get`).
///
/// - Important: On iOS 16.x, dependency registration happens synchronously at
///   the call site. When `compatBinding` is constructed inside an `@escaping`
///   closure (such as `ForEach` or a lazy builder) that runs outside
///   `WithPerceptionTracking`, the read is not tracked unless either that
///   closure is wrapped in `WithPerceptionTracking` or the enclosing tracked
///   body also touches the observed property.
@MainActor
func compatBinding<T>(
    get: @escaping () -> T,
    set: @escaping (T) -> Void
) -> Binding<T> {
    if #unavailable(iOS 17.0) {
        _ = get()
    }
    nonisolated(unsafe) let read = get
    nonisolated(unsafe) let write = set
    return Binding(
        get: { _perceptionUnscanned(read) },
        set: { newValue in write(newValue) }
    )
}
