import Foundation
import ReactorKit

// MARK: - Simulated Auth API

enum AuthError: Error, LocalizedError {
  case invalidCredentials
  case serverError

  var errorDescription: String? {
    switch self {
    case .invalidCredentials: return "Invalid email or password."
    case .serverError:        return "Something went wrong. Please try again."
    }
  }
}

private enum AuthAPI {
  static func login(email: String, password: String) async throws -> String {
    try await Task.sleep(nanoseconds: 1_200_000_000)
    guard email == "user@example.com", password == "password" else {
      throw AuthError.invalidCredentials
    }
    return "mock-token-\(UUID().uuidString.prefix(8))"
  }
}

// MARK: - Reactor

final class LoginReactor: ReactorCore<LoginReactor.Action, LoginReactor.Mutation, LoginReactor.State> {

  enum Action {
    case setEmail(String)
    case setPassword(String)
    case login
    case logout
  }

  enum Mutation {
    case setEmail(String)
    case setPassword(String)
    case setLoading(Bool)
    case setError(String?)
    case loginSucceeded(token: String)
    case logout
  }

  struct State {
    var email: String = ""
    var password: String = ""
    var isLoading: Bool = false
    var errorMessage: String? = nil

    // Derived — computed inside reduce, never sent as a separate mutation
    var isLoginEnabled: Bool { !email.isEmpty && password.count >= 6 }

    // Pulse fires on every assignment, even with the same token value
    @Pulse var authToken: String? = nil
  }

  init() {
    super.init(initialState: State())
    start()
  }

  override func mutate(action: Action) -> AsyncStream<Mutation> {
    switch action {
    case .setEmail(let v):    return AsyncStream { $0.yield(.setEmail(v));    $0.finish() }
    case .setPassword(let v): return AsyncStream { $0.yield(.setPassword(v)); $0.finish() }
    case .logout:             return AsyncStream { $0.yield(.logout);          $0.finish() }

    case .login:
      let (email, password) = (currentState.email, currentState.password)
      return AsyncStream { continuation in
        Task {
          continuation.yield(.setLoading(true))
          continuation.yield(.setError(nil))
          do {
            let token = try await AuthAPI.login(email: email, password: password)
            continuation.yield(.loginSucceeded(token: token))
          } catch let error as AuthError {
            continuation.yield(.setError(error.errorDescription))
          } catch {
            continuation.yield(.setError(AuthError.serverError.errorDescription))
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
    case .setEmail(let v):           state.email = v
    case .setPassword(let v):        state.password = v
    case .setLoading(let v):         state.isLoading = v
    case .setError(let v):           state.errorMessage = v
    case .loginSucceeded(let token): state.authToken = token
    case .logout:
      state.authToken = nil
      state.email = ""
      state.password = ""
    }
    return state
  }
}
