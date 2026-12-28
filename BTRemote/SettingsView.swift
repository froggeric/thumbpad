import BTHIDKit
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var lowEnergy: HIDPeripheral
    @EnvironmentObject private var sender: HIDSender
    @EnvironmentObject private var names: DeviceNameStore
    @Environment(\.hid) private var hid
    @State private var showReset = false
    @AppStorage(AppSettings.touchpadSensitivityKey) private var touchpadSensitivity = AppSettings.defaultPointerSensitivity
    @AppStorage(AppSettings.scrollSensitivityKey) private var scrollSensitivity = AppSettings.defaultScrollSensitivity
    @AppStorage(HIDSettings.developerModeKey) private var developerMode = false
    @AppStorage(HIDSettings.forceServiceChangedKey) private var forceServiceChanged = true
    @AppStorage(AppSettings.hasSeenWelcomeKey) private var hasSeenWelcome = false
    @AppStorage(AppSettings.colorSchemeKey) private var selectedTheme = "system"
    @AppStorage(AppSettings.languageKey) private var languageRawValue = AppLanguage.system.rawValue
    #if os(macOS)
        @EnvironmentObject private var classic: HIDClassicDevice
        @AppStorage(AppSettings.topEdgeCrossingKey) private var topEdgeCrossing = true
        @AppStorage(AppSettings.ipadVirtualWidthKey) private var ipadVirtualWidth = AppSettings.defaultIPadVirtualWidth
        @AppStorage(AppSettings.ipadVirtualHeightKey) private var ipadVirtualHeight = AppSettings.defaultIPadVirtualHeight
        @AppStorage(AppSettings.macPointerSensitivityKey) private var macPointerSensitivity = AppSettings.defaultMacPointerSensitivity
    #endif
    #if os(iOS)
        @AppStorage(AppSettings.autoAdvertiseKey) private var autoAdvertise = true
    #endif

    var body: some View {
        #if os(macOS)
            NavigationStack {
                form
                    .formStyle(.grouped)
                    .navigationTitle(L10n.Tab.settings)
            }
        #else
            NavigationView {
                form.navigationTitle(L10n.Tab.settings)
            }
            .navigationViewStyle(.stack)
        #endif
    }

    private var form: some View {
        Form {
            Section {
                Picker(selection: $languageRawValue) {
                    ForEach(AppLanguage.allCases) { language in
                        Text(language.title).tag(language.rawValue)
                    }
                } label: {
                    Label(L10n.Settings.language, image: Icon.language.image)
                }
            }
            Section(header: Text(L10n.Appearance.settings)) {
                Picker(L10n.Appearance.settings, selection: $selectedTheme) {
                    Text(L10n.Appearance.system).tag("system")
                    Text(L10n.Appearance.light).tag("light")
                    Text(L10n.Appearance.dark).tag("dark")
                }
                .pickerStyle(.segmented)
            }
            Section(header: Text(L10n.Settings.trackpad)) {
                sensitivityRow(L10n.Settings.trackingSpeed, value: $touchpadSensitivity, range: AppSettings.pointerSensitivityRange)
                sensitivityRow(L10n.Settings.scrollSpeed, value: $scrollSensitivity, range: AppSettings.scrollSensitivityRange)
                NavigationLink {
                    TrackpadGestureSettingsView()
                } label: {
                    Label(L10n.Gesture.sectionTitle, image: Icon.gesture.image)
                }
            }
            #if os(macOS)
                Section(
                    header: Text(verbatim: "Top Edge Crossing"),
                    footer: Text(
                        verbatim: "Push past the top edge of your Mac screen to control iPad. "
                            + "Push down past the bottom threshold or press Control + Option to return."
                    )
                ) {
                    Toggle("Cross top edge to iPad", isOn: $topEdgeCrossing)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(verbatim: "iPad pointer speed")
                            Spacer()
                            Text(macPointerSensitivity, format: .number.precision(.fractionLength(1)))
                                .foregroundColor(.secondary)
                                + Text(verbatim: "×").foregroundColor(.secondary)
                        }
                        Slider(value: $macPointerSensitivity, in: AppSettings.macPointerSensitivityRange, step: 0.1)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(verbatim: "iPad screen width (centered)")
                            Spacer()
                            Text(verbatim: "\(Int(ipadVirtualWidth)) pt")
                                .foregroundColor(.secondary)
                        }
                        Slider(value: $ipadVirtualWidth, in: AppSettings.ipadVirtualWidthRange, step: 50)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(verbatim: "iPad screen height")
                            Spacer()
                            Text(verbatim: "\(Int(ipadVirtualHeight)) pt")
                                .foregroundColor(.secondary)
                        }
                        Slider(value: $ipadVirtualHeight, in: AppSettings.ipadVirtualHeightRange, step: 50)
                    }
                }
            #endif
            #if os(iOS)
                Section(header: Text(L10n.Settings.connection), footer: Text(L10n.Settings.autoAdvertiseHint)) {
                    Toggle(L10n.Settings.autoAdvertise, isOn: $autoAdvertise)
                }
            #endif
            Section(footer: Text(L10n.Settings.forceServiceChangedHint)) {
                Toggle(L10n.Settings.forceServiceChanged, isOn: $forceServiceChanged)
                    .onChange(of: forceServiceChanged) { if $0 { lowEnergy.scheduleServiceChanged() } }
            }
            Section {
                NavigationLink {
                    CreditsView()
                } label: {
                    Label(L10n.Credits.title, image: Icon.copyright.image)
                }
            }
            Section(header: Text(L10n.Settings.advanced)) {
                Toggle(L10n.Settings.developerMode, isOn: $developerMode)
                Link(destination: AppSettings.repoURL) {
                    Label(L10n.Settings.sourceCode, image: Icon.code.image)
                }
            }
            if developerMode, hid.isActive { batterySection }
            if developerMode { diagnosticsSection }
            resetSection
        }
        .confirmationDialog(L10n.Settings.resetConfirm, isPresented: $showReset, titleVisibility: .visible) {
            Button(L10n.Settings.reset, role: .destructive) { _resetAll() }
        }
    }

    /// reads the queue counters once a second, so a stalled host shows up as a
    /// backlog that keeps growing instead of a pointer that feels slow
    private var diagnosticsSection: some View {
        Section(header: Text(L10n.Settings.diagnostics), footer: Text(L10n.Settings.diagnosticsHint)) {
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                VStack(alignment: .leading, spacing: 4) {
                    counterRow(L10n.Settings.sentReports, sender.sentReports)
                    counterRow(L10n.Settings.queuedReports, lowEnergy.queuedReports)
                    counterRow(L10n.Settings.droppedReports, lowEnergy.droppedReports)
                    #if os(macOS)
                        counterRow(L10n.Settings.queuedReports, classic.queuedReports)
                        counterRow(L10n.Settings.droppedReports, classic.droppedReports)
                    #endif
                }
            }
        }
    }

    private func counterRow(_ title: LocalizedStringKey, _ value: Int) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(verbatim: "\(value)")
                .monospacedDigit()
                .foregroundColor(.secondary)
        }
    }

    private var resetSection: some View {
        Section {
            Button(role: .destructive) { showReset = true } label: {
                Label(L10n.Settings.reset, image: Icon.delete.image)
            }
        }
    }

    private func _resetAll() {
        names.clear()
        if let bundleID = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: bundleID)
        }
        hasSeenWelcome = false
    }

    private var batterySection: some View {
        Section(header: Text(L10n.Section.battery)) {
            Slider(
                value: Binding(
                    get: { Double(hid.batteryLevel) },
                    set: { hid.updateBattery(UInt8($0)) }
                ),
                in: 0 ... 100,
                step: 1
            )
            HStack {
                Text(L10n.Battery.level)
                Spacer()
                Text(Double(hid.batteryLevel) / 100, format: .percent.precision(.fractionLength(0)))
                    .foregroundColor(.secondary)
            }
        }
    }

    private func sensitivityRow(_ title: LocalizedStringKey, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                Spacer()
                Text(value.wrappedValue, format: .number.precision(.fractionLength(1)))
                    .foregroundColor(.secondary)
                    + Text(verbatim: "×").foregroundColor(.secondary)
            }
            Slider(value: value, in: range, step: 0.1)
        }
    }
}

#if DEBUG
    #Preview {
        #if os(iOS)
            SettingsView()
                .environmentObject(HIDPeripheral(profile: Combo()))
                .environmentObject(HIDCentral())
                .environmentObject(DeviceNameStore())
        #else
            SettingsView()
                .environmentObject(HIDPeripheral(profile: Combo()))
                .environmentObject(HIDCentral())
                .environmentObject(DeviceNameStore())
                .environmentObject(HIDClassicDevice(profile: Combo()))
        #endif
    }
#endif
