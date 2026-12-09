import SwiftUI

@main
struct PlantWaterApp: App {
    @StateObject private var zoneStore = ZoneStore()

    init() {
        NotificationManager.shared.requestAuthorization()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(zoneStore)
                .onAppear {
                    NotificationManager.shared.registerBackgroundTask {
                        zoneStore.zones
                    }
                    NotificationManager.shared.refreshDailyNotifications(for: zoneStore.zones)
                }
        }
    }
}
