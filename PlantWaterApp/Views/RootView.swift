import SwiftUI

struct RootView: View {
    var body: some View {
        TabView {
            ZoneListView()
                .tabItem { Label("Checklist", systemImage: "checklist") }

            OverviewMapView()
                .tabItem { Label("Bản đồ", systemImage: "map.fill") }
        }
        .tint(AppTheme.leafGreen)
    }
}

#Preview {
    RootView().environmentObject(ZoneStore())
}
