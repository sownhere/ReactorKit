import SwiftUI
import ReactorKit

struct LoginView: ReactorView {
  @State var reactor = LoginReactor()
  @State private var isLoggedIn = false

  var body: some View {
    // Best practice: reactorBound wraps content and ties bind(reactor:) to view lifecycle —
    // the async task is cancelled automatically when the view disappears.
    reactorBound {
      let state = reactor.currentState
      Group {
        if isLoggedIn {
          HomeView(
            token: state.$authToken.value ?? "",
            onLogout: {
              reactor.send(.logout)
              isLoggedIn = false
            }
          )
        } else {
          LoginFormView(reactor: reactor)
        }
      }
      .navigationTitle(isLoggedIn ? "Home" : "Login")
      // Pulse: fires on every authToken assignment — triggers navigation even on re-login
      .onChange(of: state.$authToken.valueUpdatedCount) { _, _ in
        if state.$authToken.value != nil {
          isLoggedIn = true
        }
      }
    }
  }

  // Best practice: bind(reactor:) for async work scoped to view visibility.
  // This cancels automatically when LoginView leaves the screen.
  func bind(reactor: LoginReactor) async {
    // Example: listen for deep-link or push-notification driven auto-login tokens here.
    // For now this serves as a documented extension point.
  }
}

// MARK: - Login Form

private struct LoginFormView: View {
  let reactor: LoginReactor

  var body: some View {
    let state = reactor.currentState
    Form {
      Section("Credentials") {
        TextField("Email", text: Binding(
          get: { state.email },
          set: { reactor.send(.setEmail($0)) }
        ))
        #if os(iOS)
        .keyboardType(.emailAddress)
        .textInputAutocapitalization(.never)
        #endif

        SecureField("Password (min 6 chars)", text: Binding(
          get: { state.password },
          set: { reactor.send(.setPassword($0)) }
        ))
      }

      if let error = state.errorMessage {
        Section {
          Label(error, systemImage: "exclamationmark.circle.fill")
            .foregroundStyle(.red)
            .font(.footnote)
        }
      }

      Section {
        Button {
          reactor.send(.login)
        } label: {
          HStack {
            Spacer()
            if state.isLoading {
              ProgressView()
              Text("Signing in…")
            } else {
              Text("Sign In")
                .bold()
            }
            Spacer()
          }
        }
        .disabled(!state.isLoginEnabled || state.isLoading)
      }

      Section("Demo credentials") {
        VStack(alignment: .leading, spacing: 4) {
          Text("Email: user@example.com")
          Text("Password: password")
        }
        .font(.caption)
        .foregroundStyle(.secondary)
      }
    }
  }
}

// MARK: - Home (post-login)

private struct HomeView: View {
  let token: String
  let onLogout: () -> Void

  var body: some View {
    VStack(spacing: 24) {
      Image(systemName: "checkmark.seal.fill")
        .font(.system(size: 64))
        .foregroundStyle(.green)

      Text("Logged in successfully")
        .font(.title2.bold())

      Text("Token: \(token)")
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(.horizontal)
        .multilineTextAlignment(.center)

      Button("Logout", role: .destructive, action: onLogout)
        .buttonStyle(.borderedProminent)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}

#Preview {
  NavigationStack { LoginView() }
}
