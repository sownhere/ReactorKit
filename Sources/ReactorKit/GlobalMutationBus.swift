import Foundation

/// A broadcast bus that delivers mutations to any number of reactors via `transform(mutation:)`.
///
/// One bus instance exists per `Mutation` type (`GlobalMutationBus<MyMutation>.shared`).
/// This makes it easy to broadcast app-wide events into specific reactors without tight coupling.
///
/// ## Usage
///
/// **Broadcast a mutation from anywhere (e.g. a session manager):**
/// ```swift
/// GlobalMutationBus<AppEvent>.shared.broadcast(.userDidLogout)
/// ```
///
/// **Receive it in a reactor via `transform(mutation:)`:**
/// ```swift
/// @ObservationIgnored private var busToken: UUID?
///
/// override func transform(mutation: AsyncStream<Mutation>) -> AsyncStream<Mutation> {
///   let (busStream, token) = GlobalMutationBus<Mutation>.shared.subscribe()
///   busToken = token
///   return AsyncStream.merge(mutation, busStream)
/// }
///
/// deinit {
///   if let token = busToken {
///     Task { @MainActor in GlobalMutationBus<Mutation>.shared.unsubscribe(token) }
///   }
/// }
/// ```
@MainActor
public final class GlobalMutationBus<Mutation: Sendable> {
    
    // MARK: - Singleton
    public static var shared: GlobalMutationBus<Mutation> {
        // One instance per concrete Mutation type, stored in a nonisolated registry.
        SharedRegistry.instance(for: ObjectIdentifier(Mutation.self)) {
            GlobalMutationBus<Mutation>()
        }
    }
    
    // MARK: - Subscribers
    private var subscribers: [UUID: AsyncStream<Mutation>.Continuation] = [:]
    
    private init() {}
    
    // MARK: - Public API
    /// Broadcast a mutation to all active subscribers.
    public func broadcast(_ mutation: Mutation) {
        for continuation in subscribers.values {
            continuation.yield(mutation)
        }
    }
    
    /// Subscribe to all future broadcasts. Returns a stream and a token.
    /// Store the token and pass it to `unsubscribe(_:)` when done (e.g. in reactor's `deinit`).
    public func subscribe() -> (stream: AsyncStream<Mutation>, token: UUID) {
        let token = UUID()
        let (stream, continuation) = AsyncStream<Mutation>.makeStream()
        subscribers[token] = continuation
        return (stream, token)
    }
    
    /// Stop delivering mutations to the subscriber identified by `token`.
    /// The subscriber's stream will finish after this call.
    public func unsubscribe(_ token: UUID) {
        subscribers[token]?.finish()
        subscribers.removeValue(forKey: token)
    }
}

// MARK: - Internal singleton registry
/// Nonisolated storage for per-type `GlobalMutationBus` singletons.
private enum SharedRegistry {
    private static var instances: [ObjectIdentifier: AnyObject] = [:]
    private static let lock = NSLock()
    
    static func instance<T: AnyObject>(
        for key: ObjectIdentifier,
        makeNew: () -> T
    ) -> T {
        lock.lock()
        defer { lock.unlock() }
        if let existing = instances[key] as? T { return existing }
        let new = makeNew()
        instances[key] = new
        return new
    }
}
