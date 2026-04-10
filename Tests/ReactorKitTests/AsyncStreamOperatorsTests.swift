import XCTest
@testable import ReactorKit

@MainActor
final class AsyncStreamOperatorsTests: XCTestCase {

  // MARK: - debounce

  func test_debounce_emitsAfterQuietPeriod() async throws {
    let (stream, cont) = AsyncStream<Int>.makeStream()
    let debounced = stream.debounce(for: .milliseconds(50))

    var received: [Int] = []
    let task = Task {
      for await value in debounced { received.append(value) }
    }

    cont.yield(1)
    cont.yield(2)
    cont.yield(3)
    // Wait longer than the debounce window
    try await Task.sleep(for: .milliseconds(120))
    cont.finish()
    await task.value

    // Only the last value in the rapid burst should have been emitted
    XCTAssertEqual(received, [3])
  }

  func test_debounce_resetOnNewValue() async throws {
    let (stream, cont) = AsyncStream<Int>.makeStream()
    let debounced = stream.debounce(for: .milliseconds(60))

    var received: [Int] = []
    let task = Task {
      for await value in debounced { received.append(value) }
    }

    cont.yield(1)
    try await Task.sleep(for: .milliseconds(30))  // before debounce fires
    cont.yield(2)                                  // resets the timer
    try await Task.sleep(for: .milliseconds(120)) // let debounce fire for 2
    cont.finish()
    await task.value

    XCTAssertEqual(received, [2])
  }

  func test_debounce_finishPropagates() async throws {
    let (stream, cont) = AsyncStream<Int>.makeStream()
    let debounced = stream.debounce(for: .milliseconds(30))

    var received: [Int] = []
    let task = Task {
      for await value in debounced { received.append(value) }
    }

    cont.yield(42)
    cont.finish()  // finish immediately after one element
    await task.value

    XCTAssertEqual(received, [42])
  }

  // MARK: - throttle

  func test_throttle_leading_emitsFirst() async throws {
    let (stream, cont) = AsyncStream<Int>.makeStream()
    let throttled = stream.throttle(for: .milliseconds(100), latest: false)

    var received: [Int] = []
    let task = Task {
      for await value in throttled { received.append(value) }
    }

    // Rapid burst — only the first should emit in this window
    for i in 1...5 { cont.yield(i) }
    try await Task.sleep(for: .milliseconds(50))
    cont.finish()
    await task.value

    XCTAssertEqual(received.first, 1)
    XCTAssertEqual(received.count, 1)
  }

  func test_throttle_latest_emitsLastInWindow() async throws {
    let (stream, cont) = AsyncStream<Int>.makeStream()
    let throttled = stream.throttle(for: .milliseconds(60), latest: true)

    var received: [Int] = []
    let task = Task {
      for await value in throttled { received.append(value) }
    }

    // Rapid burst inside one window
    for i in 1...5 { cont.yield(i) }
    // Wait past the window so element 5 is emitted as the trailing edge before element 10 opens a new window
    try await Task.sleep(for: .milliseconds(100))
    cont.yield(10)   // opens a new window
    try await Task.sleep(for: .milliseconds(30))
    cont.finish()
    await task.value

    // First window: leading=1, trailing=5. Second window: leading=10.
    XCTAssertTrue(received.contains(1))
    XCTAssertTrue(received.contains(5))
    XCTAssertTrue(received.contains(10))
  }

  // MARK: - merge

  func test_merge_emitsFromAllStreams() async throws {
    let (s1, c1) = AsyncStream<Int>.makeStream()
    let (s2, c2) = AsyncStream<Int>.makeStream()
    let merged = AsyncStream.merge(s1, s2)

    var received: [Int] = []
    let task = Task {
      for await value in merged { received.append(value) }
    }

    c1.yield(1)
    c2.yield(2)
    c1.yield(3)
    c2.finish()
    c1.finish()
    await task.value

    XCTAssertTrue(received.contains(1))
    XCTAssertTrue(received.contains(2))
    XCTAssertTrue(received.contains(3))
    XCTAssertEqual(received.count, 3)
  }

  func test_merge_finishesWhenAllSourcesFinish() async throws {
    let (s1, c1) = AsyncStream<Int>.makeStream()
    let (s2, c2) = AsyncStream<Int>.makeStream()
    let merged = AsyncStream.merge(s1, s2)

    var finished = false
    let task = Task {
      for await _ in merged {}
      finished = true
    }

    c1.finish()
    try await Task.sleep(for: .milliseconds(20))
    XCTAssertFalse(finished)  // s2 still open

    c2.finish()
    await task.value
    XCTAssertTrue(finished)
  }
}
