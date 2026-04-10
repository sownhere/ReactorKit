import Foundation

/// A test stub that short-circuits the Action→Mutation→State pipeline.
///
/// Enable stub mode by accessing `reactor.stub` **before** calling `start()`.
/// Once enabled, `send()` routes actions here instead of through `mutate()`/`reduce()`.
/// State changes only happen via `stub.setState()`.
///
/// Usage in tests:
/// ```swift
/// let reactor = CounterReactor()
/// _ = reactor.stub           // enables stub mode (must be before start())
///
/// // Assert actions sent by the view
/// reactor.send(.increment)
/// XCTAssertEqual(reactor.stub.actions.last, .increment)
/// XCTAssertEqual(reactor.currentState.count, 0)  // pipeline never ran
///
/// // Inject state to test view rendering
/// reactor.stub.setState(CounterReactor.State(count: 42))
/// XCTAssertEqual(reactor.currentState.count, 42)
/// ```
@MainActor
public final class ReactorStub<Action, Mutation, State> {
    
    // MARK: - Recorded actions
    private(set) public var actions: [Action] = []
    
    // MARK: - State injection
    private let stateUpdater: (State) -> Void
    
    internal init(stateUpdater: @escaping (State) -> Void) {
        self.stateUpdater = stateUpdater
    }
    
    // MARK: - Public API
    /// Simulate an action as if sent from a view. Records it; does NOT run the pipeline.
    public func recordAction(_ action: Action) {
        actions.append(action)
    }
    
    /// Directly override the reactor's state, bypassing mutate() and reduce().
    public func setState(_ state: State) {
        stateUpdater(state)
    }
    
    /// Clear the recorded action log.
    public func clearActions() {
        actions = []
    }
    
    // MARK: - Internal
    /// Called by ReactorCore.send() when isStubEnabled == true.
    internal func receive(_ action: Action) {
        actions.append(action)
    }
}
