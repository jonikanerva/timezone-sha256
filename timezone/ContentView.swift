import SwiftUI
import TimezoneCore

struct ContentView: View {
    private let period = DayPeriod(hour: Calendar.current.component(.hour, from: .now))

    var body: some View {
        VStack {
            Image(systemName: period == .day ? "sun.max" : "moon")
                .imageScale(.large)
                .foregroundStyle(.tint)
            Text("Hello, world!")
        }
        .padding()
    }
}

#Preview {
    ContentView()
}
