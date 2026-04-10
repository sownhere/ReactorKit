import Foundation
import Observation

/// The base class that implements the Action→Mutation→State pipeline using Swift Concurrency.
///
/// Subclass this (or use the `Reactor` protocol directly if you manage the Task yourself).
/// The pipeline Task is cancelled automatically when the reactor is deallocated.
///
/// ```swift
/// final class CounterReactor: ReactorCore<CounterReactor.Action, CounterReactor.Mutation, CounterReactor.State> {
///   enum Action { case increment }
///   enum Mutation { case increase }
///   struct State { var count = 0 }
///
///   init() { super.init(initialState: State()) }
///
///   override func mutate(action: Action) -> AsyncStream<Mutation> {
///     AsyncStream { $0.yield(.increase); $0.finish() }
///   }
///
///   override func reduce(state: State, mutation: Mutation) -> State {
///     var s = state; s.count += 1; return s
///   }
/// }
/// ```
/// 
@Observable
@MainActor
open class ReactorCore<Action, Mutation, State>: Reactor {
    // MARK: - State
    // `public` (not `open`) because @Observable's backing store must be private — no conflict.
    public var currentState: State
    public let initialState: State
    
    // MARK: - Action channel
    // @ObservationIgnored + nonisolated(unsafe): opts these out of observation tracking
    // so deinit (always nonisolated) can cancel them safely.
    @ObservationIgnored private nonisolated(unsafe) var actionContinuation: AsyncStream<Action>.Continuation?
    @ObservationIgnored private nonisolated(unsafe) var pipelineTask: Task<Void, Never>?
    
    // MARK: - Stub support
    /// When true, send() routes actions into the stub instead of the real pipeline.
    /// Access `reactor.stub` before calling `start()` to enable this automatically.
    @ObservationIgnored public private(set) var isStubEnabled: Bool = false
    @ObservationIgnored private var _stub: ReactorStub<Action, Mutation, State>?
    
    /// Accessing this property implicitly enables stub mode.
    /// **Must be accessed before `start()`** — the pipeline ignores actions once running.
    public var stub: ReactorStub<Action, Mutation, State> {
        if _stub == nil {
            _stub = ReactorStub { [weak self] state in self?.currentState = state }
            isStubEnabled = true
        }
        return _stub!
    }
    
    // MARK: - Init / deinit
    public init(initialState: State) {
        self.initialState = initialState
        self.currentState = initialState
    }
    
    /// Call `start()` once your subclass is fully initialised (typically at the end of `init`).
    /// Separating start from init lets subclasses finish their own setup before the pipeline fires.
    public func start() {
        let (actionStream, continuation) = AsyncStream<Action>.makeStream()
        actionContinuation = continuation
        
        pipelineTask = Task { [weak self] in
            guard let self else { return }
            await self.runPipeline(actionStream: actionStream)
        }
    }
    
    deinit {
        pipelineTask?.cancel()
        actionContinuation?.finish()
    }
    
    // MARK: - Send
    /// Send an action into the reactor. Call this from your SwiftUI view.
    /// When `isStubEnabled`, routes to the stub recorder instead of the pipeline.
    public func send(_ action: Action) {
        if isStubEnabled {
            _stub?.receive(action)
        } else {
            actionContinuation?.yield(action)
        }
    }
    
    // MARK: - Pipeline
    private func runPipeline(actionStream: AsyncStream<Action>) async {
        guard !isStubEnabled else { return }
        let transformedActions = transform(action: actionStream)
        
        // Build a mutation stream by serially processing each action through mutate().
        // Serial (not concurrent): action N's mutations are fully emitted before action N+1 starts.
        // This guarantees mutation ordering matches action ordering.
        let (mutationStream, mutationContinuation) = AsyncStream<Mutation>.makeStream()
        
        let fanOutTask = Task { [weak self] in
            for await action in transformedActions {
                guard let self else { break }
                for await mutation in self.mutate(action: action) {
                    mutationContinuation.yield(mutation)
                }
            }
            mutationContinuation.finish()
        }
        
        let transformedMutations = transform(mutation: mutationStream)
        
        // Build state stream via scan
        let (stateStream, stateContinuation) = AsyncStream<State>.makeStream()
        
        let scanTask = Task { [weak self] in
            guard let self else { return }
            var state = self.initialState
            for await mutation in transformedMutations {
                state = self.reduce(state: state, mutation: mutation)
                stateContinuation.yield(state)
            }
            stateContinuation.finish()
        }
        
        // Consume the transformed state stream and publish to currentState on MainActor
        for await newState in transform(state: stateStream) {
            self.currentState = newState
        }
        
        fanOutTask.cancel()
        scanTask.cancel()
    }
    
    // MARK: - Overridable hooks (delegates to Reactor protocol defaults)
    open func mutate(action: Action) -> AsyncStream<Mutation> {
        AsyncStream { $0.finish() }
    }
    
    open func reduce(state: State, mutation: Mutation) -> State { state }
    
    open func transform(action: AsyncStream<Action>) -> AsyncStream<Action> { action }
    open func transform(mutation: AsyncStream<Mutation>) -> AsyncStream<Mutation> { mutation }
    open func transform(state: AsyncStream<State>) -> AsyncStream<State> { state }
}
