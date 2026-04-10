import XCTest
@testable import ReactorKit

@MainActor
final class GlobalMutationBusTests: XCTestCase {

  // Use a local bus per test (not shared) to avoid inter-test pollution
  private func makeBus<M: Sendable>(_ type: M.Type) -> GlobalMutationBus<M> {
    // Access shared — tests use distinct Mutation types to stay isolated
    GlobalMutationBus<M>.shared
  }

  func test_bus_broadcastReachesSubscriber() async throws {
    enum Evt: Sendable { case ping }
    let bus = GlobalMutationBus<Evt>.shared
    let (stream, token) = bus.subscribe()
    defer { bus.unsubscribe(token) }

    var received: [Evt] = []
    let task = Task {
      for await e in stream { received.append(e) }
    }

    bus.broadcast(.ping)
    try await Task.sleep(for: .milliseconds(20))
    bus.unsubscribe(token)
    await task.value

    XCTAssertEqual(received.count, 1)
  }

  func test_bus_multipleSubscribers() async throws {
    enum Multi: Sendable { case tick }
    let bus = GlobalMutationBus<Multi>.shared
    let (s1, t1) = bus.subscribe()
    let (s2, t2) = bus.subscribe()
    defer { bus.unsubscribe(t1); bus.unsubscribe(t2) }

    var r1: [Multi] = [], r2: [Multi] = []
    let task1 = Task { for await e in s1 { r1.append(e) } }
    let task2 = Task { for await e in s2 { r2.append(e) } }

    bus.broadcast(.tick)
    try await Task.sleep(for: .milliseconds(20))
    bus.unsubscribe(t1)
    bus.unsubscribe(t2)
    await task1.value
    await task2.value

    XCTAssertEqual(r1.count, 1)
    XCTAssertEqual(r2.count, 1)
  }

  func test_bus_unsubscribeStopsDelivery() async throws {
    enum Stop: Sendable { case go }
    let bus = GlobalMutationBus<Stop>.shared
    let (stream, token) = bus.subscribe()

    var received: [Stop] = []
    let task = Task { for await e in stream { received.append(e) } }

    bus.broadcast(.go)
    try await Task.sleep(for: .milliseconds(20))
    bus.unsubscribe(token)      // stream finishes here
    await task.value

    let countAfterUnsub = received.count
    bus.broadcast(.go)          // should not reach the unsubscribed stream
    try await Task.sleep(for: .milliseconds(20))
    XCTAssertEqual(received.count, countAfterUnsub)
  }

  func test_bus_reactorTransformIntegration() async throws {
    // A reactor that merges global bus mutations into its own pipeline
    enum BusEvent: Sendable { case external }

    final class BusReactor: ReactorCore<BusEvent, BusEvent, BusReactor.State> {
      struct State { var externalCount = 0 }
      @ObservationIgnored var busToken: UUID?

      init() {
        super.init(initialState: State())
        start()
      }

      override func transform(mutation: AsyncStream<BusEvent>) -> AsyncStream<BusEvent> {
        let (busStream, token) = GlobalMutationBus<BusEvent>.shared.subscribe()
        busToken = token
        return AsyncStream.merge(mutation, busStream)
      }

      override func reduce(state: State, mutation: BusEvent) -> State {
        var s = state
        switch mutation {
        case .external: s.externalCount += 1
        }
        return s
      }
    }

    let reactor = BusReactor()
    XCTAssertEqual(reactor.currentState.externalCount, 0)

    // Yield to let the pipeline Task start and call transform(mutation:) — which registers the subscription
    try await Task.sleep(for: .milliseconds(20))

    GlobalMutationBus<BusEvent>.shared.broadcast(.external)
    try await Task.sleep(for: .milliseconds(50))

    XCTAssertEqual(reactor.currentState.externalCount, 1)

    if let token = reactor.busToken {
      GlobalMutationBus<BusEvent>.shared.unsubscribe(token)
    }
  }
}
