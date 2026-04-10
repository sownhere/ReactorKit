import Foundation
import ReactorKit

struct SearchResult: Identifiable, Equatable {
  let id: UUID
  let title: String
  let subtitle: String
}

// MARK: - Simulated API

private enum SearchAPI {
  static func search(query: String) async throws -> [SearchResult] {
    try await Task.sleep(nanoseconds: 600_000_000)
    guard !query.isEmpty else { return [] }
    return (1...5).map { i in
      SearchResult(
        id: UUID(),
        title: "\(query) result \(i)",
        subtitle: "Category \(["Swift", "iOS", "SwiftUI", "Combine", "Concurrency"][i - 1])"
      )
    }
  }
}

// MARK: - Reactor

final class SearchReactor: ReactorCore<SearchReactor.Action, SearchReactor.Mutation, SearchReactor.State> {

  enum Action {
    case updateQuery(String)
  }

  enum Mutation {
    case setQuery(String)
    case setLoading(Bool)
    case setResults([SearchResult])
    case setError(String?)
  }

  struct State {
    var query: String = ""
    var results: [SearchResult] = []
    var isLoading: Bool = false
    var errorMessage: String? = nil
  }

  init() {
    super.init(initialState: State())
    start()
  }

  // Best practice: debounce the whole action stream — no hand-rolled Task/cancellation needed.
  override func transform(action: AsyncStream<Action>) -> AsyncStream<Action> {
    action.debounce(for: .milliseconds(400))
  }

  override func mutate(action: Action) -> AsyncStream<Mutation> {
    switch action {
    case .updateQuery(let query):
      let trimmed = query.trimmingCharacters(in: .whitespaces)
      guard !trimmed.isEmpty else {
        return AsyncStream {
          $0.yield(.setQuery(query))
          $0.yield(.setResults([]))
          $0.finish()
        }
      }
      return AsyncStream { continuation in
        Task {
          continuation.yield(.setQuery(query))
          continuation.yield(.setLoading(true))
          continuation.yield(.setError(nil))
          do {
            let results = try await SearchAPI.search(query: trimmed)
            continuation.yield(.setResults(results))
          } catch {
            continuation.yield(.setError("Search failed. Please try again."))
          }
          continuation.yield(.setLoading(false))
          continuation.finish()
        }
      }
    }
  }

  override func reduce(state: State, mutation: Mutation) -> State {
    var state = state
    switch mutation {
    case .setQuery(let q):   state.query = q
    case .setLoading(let v): state.isLoading = v
    case .setResults(let r): state.results = r
    case .setError(let e):   state.errorMessage = e
    }
    return state
  }
}
