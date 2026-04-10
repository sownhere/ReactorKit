import SwiftUI
import ReactorKit

struct SearchView: ReactorView {
  @State var reactor = SearchReactor()

  var body: some View {
    // Best practice: reactorBound wraps content and ties bind(reactor:) to view lifecycle —
    // the async task is cancelled automatically when the view disappears.
    reactorBound {
      let state = reactor.currentState
      List {
        if state.isLoading {
          HStack(spacing: 12) {
            ProgressView()
            Text("Searching for \"\(state.query)\"…")
              .foregroundStyle(.secondary)
          }
          .listRowSeparator(.hidden)
        } else if let error = state.errorMessage {
          Label(error, systemImage: "exclamationmark.triangle.fill")
            .foregroundStyle(.red)
            .listRowSeparator(.hidden)
        } else if state.results.isEmpty && !state.query.isEmpty {
          Text("No results for \"\(state.query)\"")
            .foregroundStyle(.secondary)
            .listRowSeparator(.hidden)
        } else {
          ForEach(state.results) { result in
            VStack(alignment: .leading, spacing: 4) {
              Text(result.title)
                .font(.headline)
              Text(result.subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)
          }
        }
      }
      .listStyle(.plain)
      .searchable(
        text: Binding(
          get: { state.query },
          set: { reactor.send(.updateQuery($0)) }
        ),
        prompt: "Search anything…"
      )
      .navigationTitle("Search")
      .toolbar {
        if !state.results.isEmpty {
          ToolbarItem(placement: .automatic) {
            // Best practice: reuse .updateQuery("") instead of a separate .clearResults action.
            Button("Clear") { reactor.send(.updateQuery("")) }
          }
        }
      }
    }
  }

  // Best practice: use bind(reactor:) for async work that runs while the view is visible.
  // Here we re-fire the last query so results survive a tab switch.
  func bind(reactor: SearchReactor) async {
    let q = reactor.currentState.query
    if !q.isEmpty { reactor.send(.updateQuery(q)) }
  }
}

#Preview {
  NavigationStack { SearchView() }
}
