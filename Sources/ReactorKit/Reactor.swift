import Foundation

/// A Reactor is an UI-independent layer that manages the state of a view.
/// It separates business logic from the view and is the sole owner of state transitions.
///
/// Data flow: Action → mutate() → Mutation → reduce() → State
///
/// The pipeline runs on a background actor and publishes state back on the MainActor,
/// so your SwiftUI views always receive updates on the main thread.
///
/// Usage:
/// ```swift
/// @Observable
/// final class CounterReactor: Reactor {
///   enum Action { case increment, decrement }
///   enum Mutation { case increaseCount, decreaseCount }
///   struct State { var count: Int = 0 }
///
///   var currentState = State()
///
///   func mutate(action: Action) -> AsyncStream<Mutation> {
///     switch action {
///     case .increment: return AsyncStream { $0.yield(.increaseCount); $0.finish() }
///     case .decrement: return AsyncStream { $0.yield(.decreaseCount); $0.finish() }
///     }
///   }
///
///   func reduce(state: State, mutation: Mutation) -> State {
///     var state = state
///     switch mutation {
///     case .increaseCount: state.count += 1
///     case .decreaseCount: state.count -= 1
///     }
///     return state
///   }
/// }
/// ```
@MainActor
public protocol Reactor: AnyObject {
    associatedtype Action
    associatedtype Mutation = Action
    associatedtype State
    
    /// The current view state. Observe this in SwiftUI via the @Observable macro or @Published.
    var currentState: State { get set }
    
    /// The initial state, used to seed the pipeline.
    var initialState: State { get }
    
    /// Converts an action into a stream of mutations.
    /// Perform all side effects (API calls, async work) here.
    func mutate(action: Action) -> AsyncStream<Mutation>
    
    /// Produces a new state from the previous state and a mutation.
    /// Must be a **pure function** — no side effects, no async work.
    func reduce(state: State, mutation: Mutation) -> State
    
    /// Transform the action stream before mutate(). Use for debouncing, merging global events, etc.
    /// Default: identity.
    func transform(action: AsyncStream<Action>) -> AsyncStream<Action>
    
    /// Transform the mutation stream before reduce(). Use to inject global mutations.
    /// Default: identity.
    func transform(mutation: AsyncStream<Mutation>) -> AsyncStream<Mutation>
    
    /// Transform the state stream after reduce(). Use for logging or analytics.
    /// Default: identity.
    func transform(state: AsyncStream<State>) -> AsyncStream<State>
}

// MARK: - Default implementations
extension Reactor {
    public func mutate(action: Action) -> AsyncStream<Mutation> {
        AsyncStream { $0.finish() }
    }
    
    public func reduce(state: State, mutation: Mutation) -> State {
        state
    }
    
    public func transform(action: AsyncStream<Action>) -> AsyncStream<Action> {
        action
    }
    
    public func transform(mutation: AsyncStream<Mutation>) -> AsyncStream<Mutation> {
        mutation
    }
    
    public func transform(state: AsyncStream<State>) -> AsyncStream<State> {
        state
    }
}

// MARK: - Action == Mutation shortcut
extension Reactor where Action == Mutation {
    public func mutate(action: Action) -> AsyncStream<Mutation> {
        AsyncStream { continuation in
            continuation.yield(action)
            continuation.finish()
        }
    }
}
