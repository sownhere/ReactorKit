import SwiftUI

/// A SwiftUI view that is driven by a Reactor.
///
/// The `reactor` property should be held as `@State` (for owned reactors) or
/// passed in as a parameter (for shared reactors).
///
/// Usage:
/// ```swift
/// struct CounterView: ReactorView {
///   @State var reactor = CounterReactor()
///
///   var body: some View {
///     VStack {
///       Text("\(reactor.currentState.count)")
///       Button("+") { reactor.send(.increment) }
///       Button("-") { reactor.send(.decrement) }
///     }
///     .task { await bind(reactor: reactor) }  // wires bind(reactor:) to view lifecycle
///   }
/// }
/// ```
///
/// For reactors that need to be shared across views, use `@Environment` or pass as a parameter.
public protocol ReactorView: View {
    associatedtype ReactorType: Reactor
    var reactor: ReactorType { get }
}

// MARK: - Default lifecycle hooks
public extension ReactorView {
    
    /// Override to run async work tied to the view's visibility.
    /// Called when the view appears; automatically cancelled when the view disappears.
    ///
    /// Wire it up with `.task { await bind(reactor: reactor) }` in your view's body.
    ///
    /// Example:
    /// ```swift
    /// func bind(reactor: MyReactor) async {
    ///   for await event in someAsyncSequence {
    ///     reactor.send(.handleEvent(event))
    ///   }
    /// }
    /// ```
    @MainActor func bind(reactor: ReactorType) async {}
    
    /// Wraps `content` in a SwiftUI `.task` that calls `bind(reactor:)`.
    /// The task is started on appear and cancelled on disappear.
    ///
    /// Usage:
    /// ```swift
    /// var body: some View {
    ///   reactorBound {
    ///     List { ... }
    ///       .navigationTitle("Search")
    ///   }
    /// }
    /// ```
    func reactorBound<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content().task { await bind(reactor: reactor) }
    }
}

// MARK: - View lifecycle helpers (available on any View)
public extension View {
    
    /// Attaches synchronous appear/disappear callbacks to any view.
    ///
    /// ```swift
    /// VStack { ... }
    ///   .reactorLifecycle(
    ///     onAppear:    { reactor.send(.loadData) },
    ///     onDisappear: { reactor.send(.cancelLoad) }
    ///   )
    /// ```
    func reactorLifecycle(
        onAppear: @escaping @Sendable @MainActor () -> Void = {},
        onDisappear: @escaping @Sendable @MainActor () -> Void = {}
    ) -> some View {
        self
            .onAppear { Task { @MainActor in onAppear() } }
            .onDisappear { Task { @MainActor in onDisappear() } }
    }
}
