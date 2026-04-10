import SwiftUI
import ReactorKit

struct CounterView: ReactorView {
    @State var reactor = CounterReactor()

    var body: some View {
        VStack(spacing: 32) {
            Text("\(reactor.currentState.count)")
                .font(.system(size: 80, weight: .bold, design: .rounded))
                .contentTransition(.numericText())
                .animation(.spring(), value: reactor.currentState.count)

            HStack(spacing: 24) {
                Button {
                    reactor.send(.decrement)
                } label: {
                    Image(systemName: "minus.circle.fill")
                        .font(.system(size: 44))
                        .foregroundStyle(.red)
                }
                .buttonStyle(.plain)

                Button {
                    reactor.send(.increment)
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 44))
                        .foregroundStyle(.green)
                }
                .buttonStyle(.plain)
            }

            Button("Reset") {
                reactor.send(.reset)
            }
            .buttonStyle(.borderedProminent)
            .tint(.orange)
            .disabled(!reactor.currentState.isResetEnabled)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle("Counter")
        // Reset on appear so every visit starts from zero.
        // onDisappear would not work here: the throttle is event-driven only --
        // the trailing .reset is never emitted unless another action follows it.
        .reactorLifecycle(onAppear: { reactor.send(.reset) })
    }
}

#Preview {
    NavigationStack { CounterView() }
}
