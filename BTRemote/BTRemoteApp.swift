import BTHIDKit
import SwiftUI

enum Transport: String {
    case lowEnergy, classic
}

@main
struct BTRemoteApp: App {
    #if os(iOS)
        @StateObject private var lowEnergy = HIDPeripheral(profile: Combo())
        @StateObject private var central = HIDCentral()
        @AppStorage(AppSettings.autoAdvertiseKey) private var autoAdvertise = true
        @StateObject private var watchCommands = WatchCommandReceiver()
    #else
        @StateObject private var lowEnergy = HIDPeripheral(profile: Combo())
        @StateObject private var central = HIDCentral()
        @StateObject private var classic = HIDClassicDevice(profile: Combo())
        @AppStorage(AppSettings.transportKey) private var transport = Transport.lowEnergy
    #endif

    @StateObject private var deviceNames = DeviceNameStore()
    /// shared across every rebuild of hid so one coalescer survives a drag
    @StateObject private var sender = HIDSender()
    @AppStorage(AppSettings.colorSchemeKey) private var selectedTheme = "system"
    @AppStorage(AppSettings.languageKey) private var languageRawValue = AppLanguage.system.rawValue

    private var selectedLanguage: AppLanguage {
        AppLanguage(rawValue: languageRawValue) ?? .system
    }

    private var preferredColorScheme: ColorScheme? {
        switch selectedTheme {
        case "light": .light
        case "dark": .dark
        default: nil
        }
    }

    init() {
        UserDefaults.standard.register(defaults: [HIDSettings.forceServiceChangedKey: true])
    }

    private var hid: HIDInput {
        #if os(macOS)
            HIDInput.make(lowEnergy: lowEnergy, central: central, classic: classic, transport: transport, sender: sender)
        #else
            HIDInput.make(lowEnergy: lowEnergy, central: central, sender: sender)
        #endif
    }

    var body: some Scene {
        WindowGroup {
            #if os(iOS)
                ContentView()
                    .environmentObject(lowEnergy)
                    .environmentObject(central)
                    .environmentObject(deviceNames)
                    .environmentObject(sender)
                    .environment(\.hid, hid)
                    .environment(\.locale, selectedLanguage.locale)
                    .preferredColorScheme(preferredColorScheme)
                    .onAppear {
                        watchCommands.attach(hid)
                        sender.attach("lowEnergy") { lowEnergy.send($0, $1) }
                        central.start()
                        if autoAdvertise { lowEnergy.start() }
                    }
                    .onChange(of: hid.isConnected) { connected in
                        if !connected { sender.dropPending() }
                    }
            #else
                ContentView()
                    .environmentObject(lowEnergy)
                    .environmentObject(central)
                    .environmentObject(classic)
                    .environmentObject(deviceNames)
                    .environmentObject(sender)
                    .environment(\.hid, hid)
                    .environment(\.locale, selectedLanguage.locale)
                    .preferredColorScheme(preferredColorScheme)
                    .onAppear { _start() }
                    .onChange(of: transport) { _ in _switch() }
                    .onChange(of: hid.isConnected) { connected in
                        if !connected { sender.dropPending() }
                    }
            #endif
        }
    }

    #if os(macOS)
        private func _start() {
            switch transport {
            case .classic:
                sender.attach("classic") { classic.send($0, $1) }
                classic.start()
            case .lowEnergy:
                sender.attach("lowEnergy") { lowEnergy.send($0, $1) }
                lowEnergy.start()
                central.start()
            }
        }

        private func _switch() {
            // the next transport gets the motion still queued for this one
            sender.flush()
            sender.detach()
            lowEnergy.stop()
            classic.stop()
            _start()
        }
    #endif
}
