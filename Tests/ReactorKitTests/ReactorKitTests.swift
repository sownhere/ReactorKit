import XCTest
@testable import ReactorKit

// MARK: - Counter reactor used across tests

final class CounterReactor: ReactorCore<CounterReactor.Action, CounterReactor.Mutation, CounterReactor.State> {
  enum Action { case increment, decrement, reset }
  enum Mutation { case increaseCount, decreaseCount, setCount(Int) }
  struct State: Equatable { var count: Int = 0 }

  init() {
    super.init(initialState: State())
    start()
  }

  override func mutate(action: Action) -> AsyncStream<Mutation> {
    switch action {
    case .increment:
      return AsyncStream { $0.yield(.increaseCount); $0.finish() }
    case .decrement:
      return AsyncStream { $0.yield(.decreaseCount); $0.finish() }
    case .reset:
      return AsyncStream { $0.yield(.setCount(0)); $0.finish() }
    }
  }

  override func reduce(state: State, mutation: Mutation) -> State {
    var state = state
    switch mutation {
    case .increaseCount:        state.count += 1
    case .decreaseCount:        state.count -= 1
    case .setCount(let value):  state.count = value
    }
    return state
  }
}

// MARK: - Tests

@MainActor
final class ReactorKitTests: XCTestCase {

  func test_initialState() {
    let reactor = CounterReactor()
    XCTAssertEqual(reactor.currentState.count, 0)
  }

  func test_increment() async throws {
    let reactor = CounterReactor()
    reactor.send(.increment)
    // Allow one runloop turn for the async pipeline to process
    try await Task.sleep(nanoseconds: 10_000_000)
    XCTAssertEqual(reactor.currentState.count, 1)
  }

  func test_decrement() async throws {
    let reactor = CounterReactor()
    reactor.send(.decrement)
    try await Task.sleep(nanoseconds: 10_000_000)
    XCTAssertEqual(reactor.currentState.count, -1)
  }

  func test_sequentialActions() async throws {
    let reactor = CounterReactor()
    reactor.send(.increment)
    reactor.send(.increment)
    reactor.send(.decrement)
    try await Task.sleep(nanoseconds: 50_000_000)
    XCTAssertEqual(reactor.currentState.count, 1)
  }

  func test_reset() async throws {
    let reactor = CounterReactor()
    reactor.send(.increment)
    reactor.send(.increment)
    try await Task.sleep(nanoseconds: 20_000_000)
    reactor.send(.reset)
    try await Task.sleep(nanoseconds: 20_000_000)
    XCTAssertEqual(reactor.currentState.count, 0)
  }

  // MARK: - Stub tests

  func test_stub_recordsActions() {
    let reactor = CounterReactor()
    _ = reactor.stub  // enables stub mode before start()
    reactor.send(.increment)
    reactor.send(.increment)
    XCTAssertEqual(reactor.stub.actions, [.increment, .increment])
    XCTAssertEqual(reactor.currentState.count, 0)  // pipeline never ran
  }

  func test_stub_setState() {
    let reactor = CounterReactor()
    reactor.stub.setState(CounterReactor.State(count: 99))
    XCTAssertEqual(reactor.currentState.count, 99)
  }

  func test_stub_clearActions() {
    let reactor = CounterReactor()
    reactor.send(.increment)
    reactor.send(.decrement)
    reactor.stub.clearActions()
    XCTAssertTrue(reactor.stub.actions.isEmpty)
  }

  func test_stub_doesNotRunPipeline() async throws {
    let reactor = CounterReactor()
    _ = reactor.stub  // enable before start
    for _ in 0..<10 { reactor.send(.increment) }
    try await Task.sleep(nanoseconds: 50_000_000)
    XCTAssertEqual(reactor.currentState.count, 0)
  }

  // MARK: - Pulse tests

  func test_pulse_hashable() {
    var p = Pulse(wrappedValue: 42)
    let snapshot1 = p
    p.wrappedValue = 42  // same value, new assignment → increments count
    let snapshot2 = p

    // snapshot1 and snapshot2 have different valueUpdatedCounts → different hash buckets
    var set = Set<Pulse<Int>>()
    set.insert(snapshot1)
    set.insert(snapshot2)
    XCTAssertEqual(set.count, 2)

    // Two pulses with identical valueUpdatedCount hash to the same bucket
    let p2 = Pulse(wrappedValue: 99)  // fresh pulse, count == .min, same as snapshot1
    set.insert(p2)
    XCTAssertEqual(set.count, 2)  // p2 collides with snapshot1 (same count)
  }

  func test_pulse_equatable_count_wins() {
    var p = Pulse(wrappedValue: "hello")
    let before = p
    p.wrappedValue = "hello"  // same value reassigned
    let after = p
    // Even though value is identical, count incremented → not equal
    XCTAssertNotEqual(before, after)
  }
}
