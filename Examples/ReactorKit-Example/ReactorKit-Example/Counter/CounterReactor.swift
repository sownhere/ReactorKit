import ReactorKit

final class CounterReactor: ReactorCore<CounterReactor.Action, CounterReactor.Mutation, CounterReactor.State> {

  enum Action {
    case increment
    case decrement
    case reset
  }

  enum Mutation {
    case increaseCount
    case decreaseCount
    case setCount(Int)
  }

  struct State {
    var count: Int = 0
    var isResetEnabled: Bool { count != 0 }
  }

  init() {
    super.init(initialState: State())
    start()
  }

  // Best practice: throttle rapid taps so the counter doesn't jump
  // more than once per 150 ms regardless of how fast the user taps.
  override func transform(action: AsyncStream<Action>) -> AsyncStream<Action> {
    action.throttle(for: .milliseconds(150))
  }

  override func mutate(action: Action) -> AsyncStream<Mutation> {
    switch action {
    case .increment: return AsyncStream { $0.yield(.increaseCount); $0.finish() }
    case .decrement: return AsyncStream { $0.yield(.decreaseCount); $0.finish() }
    case .reset:     return AsyncStream { $0.yield(.setCount(0));   $0.finish() }
    }
  }

  override func reduce(state: State, mutation: Mutation) -> State {
    var state = state
    switch mutation {
    case .increaseCount:
        state.count += 1
    case .decreaseCount:
        state.count -= 1
    case .setCount(let value): state.count = value
    }
    return state
  }
}
