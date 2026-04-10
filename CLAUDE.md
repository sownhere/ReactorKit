# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

A SwiftUI-native port of [ReactorKit](https://github.com/ReactorKit/ReactorKit) using **Swift Concurrency** (`async/await`, `AsyncStream`, `@MainActor`) instead of RxSwift + Combine. Zero external dependencies.

## Commands

```bash
swift build          # build the package
swift test           # run all tests
swift test --filter ReactorKitTests  # run a specific test class
```

## Architecture

Unidirectional data flow: **Action → mutate() → Mutation → reduce() → State**

### Core types

| Type | Role |
|---|---|
| `Reactor` (protocol) | Declares the three associated types and the five hooks |
| `ReactorCore<A,M,S>` | Base class that runs the pipeline as a Swift Concurrency Task |
| `ReactorView` (protocol) | Marker protocol for SwiftUI views that own a reactor |
| `Pulse<T>` | Property wrapper for one-time events inside `State` (fires on every assignment) |
| `ReactorStub` | Test helper — injects state directly, records dispatched actions |

### Pipeline internals (`ReactorCore.swift`)

```
actionContinuation  ──yield──▶  AsyncStream<Action>
                                    │ transform(action:)
                                    ▼
                      flatMap via TaskGroup ──▶ mutate(action:) → AsyncStream<Mutation>
                                    │ transform(mutation:)
                                    ▼
                              scan(reduce) ──▶ AsyncStream<State>
                                    │ transform(state:)
                                    ▼
                           @MainActor currentState
```

The fan-out uses `withTaskGroup` so concurrent mutations from one action run in parallel while preserving per-action ordering.

### Subclassing pattern

```swift
@Observable
final class MyReactor: ReactorCore<MyReactor.Action, MyReactor.Mutation, MyReactor.State> {
  // ...
  init() {
    super.init(initialState: State())
    start()   // ← must call start() after your own init is done
  }
}
```

`start()` is separate from `init` so subclasses can finish their own setup before the pipeline fires.

### SwiftUI integration

Use `@State` (owned) or pass reactor as a parameter (shared). State updates arrive on `@MainActor`.

```swift
struct MyView: ReactorView {
  @State var reactor = MyReactor()

  var body: some View {
    Text("\(reactor.currentState.someValue)")
      .onTapGesture { reactor.send(.someAction) }
  }
}
```

### Pulse usage

For one-time events (alerts, toasts, navigation), use `@Pulse` inside `State`:

```swift
struct State {
  @Pulse var errorMessage: String? = nil
}

// In SwiftUI view:
.onChange(of: reactor.currentState.$errorMessage.valueUpdatedCount) { _ in
  showAlert = true
}
```

### Testing

Tests live in `Tests/ReactorKitTests/`. Mark test classes `@MainActor` (reactors are `@MainActor`-isolated). Use `Task.sleep` to yield to the async pipeline after sending actions.
