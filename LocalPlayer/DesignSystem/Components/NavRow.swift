import SwiftUI

/// List row that pushes a route without the system disclosure chevron.
struct NavRow<Content: View>: View {
    let route: Route
    @ViewBuilder var content: () -> Content

    var body: some View {
        ZStack {
            content()
            NavigationLink(value: route) { EmptyView() }
                .opacity(0)
        }
    }
}
