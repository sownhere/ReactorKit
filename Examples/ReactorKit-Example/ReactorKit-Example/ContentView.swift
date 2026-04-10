//
//  ContentView.swift
//  ReactorKit-Example
//
//  Created by sown on 10/4/26.
//

import SwiftUI

struct ContentView: View {
    var body: some View {
        NavigationSplitView {
            List {
                NavigationLink("Counter", destination: CounterView())
                NavigationLink("Search", destination: SearchView())
                NavigationLink("Login", destination: LoginView())
            }
            .navigationTitle("ReactorKit")
        } detail: {
            Text("Select an example")
                .foregroundStyle(.secondary)
        }
    }
}

#Preview {
    ContentView()
}
