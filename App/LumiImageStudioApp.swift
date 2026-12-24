import SwiftUI

@main struct LumiImageStudioApp: App {
  @StateObject private var vm = ImageStudioViewModel()
  var body: some Scene {
    Window("Lumi Image Studio", id: "studio") {
      ContentView().environmentObject(vm).task {
        do {
          try await vm.connect()
        } catch { vm.notice = error.localizedDescription }
      }
    }.defaultSize(width: 1110, height: 748)
    Settings { SettingsView().environmentObject(vm) }
  }
}
