import Foundation

extension AsyncStream {
    // MARK: - debounce
    /// Emits an element only after `duration` has elapsed with no new elements.
    /// Each new element resets the timer. Uses `ContinuousClock`.
    ///
    /// Typical use — debounce search input in `transform(action:)`:
    /// ```swift
    /// override func transform(action: AsyncStream<Action>) -> AsyncStream<Action> {
    ///   action.debounce(for: .milliseconds(400))
    /// }
    /// ```
    public func debounce(for duration: Duration) -> AsyncStream<Element> {
        AsyncStream { continuation in
            Task {
                var pendingTask: Task<Void, Never>?
                for await element in self {
                    pendingTask?.cancel()
                    pendingTask = Task {
                        do {
                            try await Task.sleep(for: duration, clock: ContinuousClock())
                            continuation.yield(element)
                        } catch {
                            // Cancelled — a newer element arrived; discard this one.
                        }
                    }
                }
                // Source finished — wait for any pending debounce before closing.
                await pendingTask?.value
                continuation.finish()
            }
        }
    }
    
    // MARK: - throttle
    /// Emits the first element of each time window immediately (leading edge).
    /// If `latest` is `true`, also emits the most recent element at the end of the window.
    /// Uses `ContinuousClock`.
    ///
    /// Typical use — throttle rapid button taps:
    /// ```swift
    /// override func transform(action: AsyncStream<Action>) -> AsyncStream<Action> {
    ///   action.throttle(for: .seconds(1))
    /// }
    /// ```
    public func throttle(for duration: Duration, latest: Bool = true) -> AsyncStream<Element> {
        AsyncStream { continuation in
            Task {
                let clock = ContinuousClock()
                var windowStart: ContinuousClock.Instant? = nil
                var latestInWindow: Element? = nil
                var trailingTask: Task<Void, Never>?
                
                for await element in self {
                    let now = clock.now
                    
                    if let start = windowStart, now < start + duration {
                        // Inside the current window — update the latest element.
                        latestInWindow = element
                        if latest {
                            // Schedule a timer to emit the trailing edge when the window expires.
                            trailingTask?.cancel()
                            let deadline = start + duration
                            trailingTask = Task { [latestInWindow] in
                                try? await clock.sleep(until: deadline)
                                if let pending = latestInWindow {
                                    continuation.yield(pending)
                                }
                            }
                        }
                    } else {
                        // New window: cancel any pending trailing timer and open a fresh window.
                        trailingTask?.cancel()
                        trailingTask = nil
                        if latest, let pending = latestInWindow {
                            // Flush the trailing element from the previous window first.
                            continuation.yield(pending)
                        }
                        continuation.yield(element)
                        windowStart = now
                        latestInWindow = nil
                    }
                }
                
                // Source finished — cancel timer and flush any remaining trailing element.
                trailingTask?.cancel()
                if latest, let pending = latestInWindow {
                    continuation.yield(pending)
                }
                continuation.finish()
            }
        }
    }
    
    // MARK: - merge
    /// Merges multiple `AsyncStream`s into one, emitting elements from all sources concurrently.
    /// The merged stream finishes when **all** source streams finish.
    ///
    /// Used internally by `GlobalMutationBus` and available for `transform(mutation:)` composition:
    /// ```swift
    /// override func transform(mutation: AsyncStream<Mutation>) -> AsyncStream<Mutation> {
    ///   AsyncStream.merge(mutation, globalBusStream)
    /// }
    /// ```
    public static func merge(_ streams: AsyncStream<Element>...) -> AsyncStream<Element> {
        AsyncStream { continuation in
            Task {
                await withTaskGroup(of: Void.self) { group in
                    for stream in streams {
                        group.addTask {
                            for await element in stream {
                                continuation.yield(element)
                            }
                        }
                    }
                }
                continuation.finish()
            }
        }
    }
}
