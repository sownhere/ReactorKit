/// A property wrapper that emits an event even when the new value equals the old value.
///
/// Use `Pulse` in your `State` struct for one-time events (alerts, navigation triggers, toasts)
/// that should fire on every assignment, not just on value changes.
///
/// In SwiftUI, observe `$reactor.currentState.someEvent` using `.onChange(of:)` keyed on
/// `pulse.valueUpdatedCount` to react to every assignment.
///
/// Example:
/// ```swift
/// struct State {
///   @Pulse var errorMessage: String? = nil
/// }
///
/// // In reduce():
/// state.$errorMessage = "Something went wrong"   // fires even if same message repeats
///
/// // In SwiftUI view:
/// .onChange(of: reactor.currentState.$errorMessage.valueUpdatedCount) { _ in
///   showAlert = true
/// }
/// ```
@propertyWrapper
public struct Pulse<Value> {
    
    public var value: Value {
        didSet { valueUpdatedCount &+= 1 }
    }
    
    /// Increments on every assignment, even when the value doesn't change.
    /// Use this as the `onChange(of:)` key in SwiftUI views.
    public private(set) var valueUpdatedCount: UInt = .min
    
    public init(wrappedValue: Value) {
        self.value = wrappedValue
    }
    
    public var wrappedValue: Value {
        get { value }
        set { value = newValue }
    }
    
    public var projectedValue: Self { self }
}

extension Pulse: Equatable where Value: Equatable {
    public static func == (lhs: Pulse<Value>, rhs: Pulse<Value>) -> Bool {
        lhs.valueUpdatedCount == rhs.valueUpdatedCount
    }
}

extension Pulse: Sendable where Value: Sendable {}

extension Pulse: Hashable where Value: Hashable {
    public func hash(into hasher: inout Hasher) {
        // Keyed solely on valueUpdatedCount — consistent with == which also ignores value.
        hasher.combine(valueUpdatedCount)
    }
}
