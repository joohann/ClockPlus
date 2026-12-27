import SwiftUI

extension Language: Identifiable {
    var id: String { code }
}

/// Settings › General: how to open Clock Plus, clock format, language, login, quit.
struct GeneralSettingsView: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        let viaSystemClock = model.settings.openViaSystemClock
        let app = ["appName": model.appName]
        Form {
            Section(model.t("general.openSection", app)) {
                Picker(model.t("general.openSection", app), selection: model.binding(\.openViaSystemClock)) {
                    Text(model.t("general.viaSystemClock")).tag(true)
                    Text(model.t("general.ownClock")).tag(false)
                }
                .pickerStyle(.radioGroup)
                .labelsHidden()
                Text(model.t(viaSystemClock ? "general.viaSystemClockHint" : "general.ownClockHint", app))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Toggle(model.t("settings.showSeconds"), isOn: model.binding(\.showSeconds)).disabled(viaSystemClock)
                Toggle(model.t("settings.showDate"), isOn: model.binding(\.showDate)).disabled(viaSystemClock)
            }
            if viaSystemClock && model.hiddenBarRunning {
                Section(model.t("general.hiddenBarSection")) {
                    Picker(model.t("general.hiddenBarSection"), selection: model.hiddenBarMode) {
                        Text(model.t("general.hiddenBarPanel")).tag(HiddenBarMode.panel)
                        Text(model.t("general.hiddenBarWait")).tag(HiddenBarMode.wait)
                    }
                    .pickerStyle(.radioGroup)
                    .labelsHidden()
                    Text(model.t("general.hiddenBarHint", app))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Section {
                Toggle(model.t("settings.use24Hour"), isOn: model.binding(\.use24Hour))
                Toggle(model.t("settings.showDay"), isOn: model.binding(\.showDay))
                Picker(model.t("settings.language"), selection: model.language) {
                    ForEach(model.catalog.languages) { Text($0.nativeName).tag($0.code) }
                }
            }
            Section {
                Toggle(model.t("general.launchAtLogin"), isOn: model.launchAtLogin)
            }
            Section {
                HStack {
                    Text(model.t("general.optionClickHint"))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button(model.t("menu.quit", app)) { model.quit() }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 520)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// Settings › Time Zones: drag to order, double-click or right-click to rename, + and −.
struct ZonesSettingsView: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TimelineView(.everyMinute) { context in
                List(selection: $model.zoneSelection) {
                    ForEach(Array(model.zones.enumerated()), id: \.offset) { index, zone in
                        row(zone, at: context.date)
                            .tag(index)
                            .contentShape(Rectangle())
                            .simultaneousGesture(TapGesture(count: 2).onEnded { model.renameZone(at: index) })
                            .contextMenu {
                                Button(model.t("zone.rename")) { model.renameZone(at: index) }
                                Button(model.t("zone.remove")) { model.removeZone(at: index) }
                            }
                    }
                    .onMove { model.moveZones(from: $0, to: $1) }
                }
                .listStyle(.bordered(alternatesRowBackgrounds: false))
                .overlay {
                    if model.zones.isEmpty {
                        Text(model.t("menu.noZones")).foregroundStyle(.secondary)
                    }
                }
            }
            .frame(height: 220)
            HStack(spacing: 4) {
                Button { model.addZone() } label: { Image(systemName: "plus").frame(width: 14) }
                Button {
                    if let index = model.zoneSelection { model.removeZone(at: index); model.zoneSelection = nil }
                } label: { Image(systemName: "minus").frame(width: 14) }
                .disabled(model.zoneSelection == nil)
                Spacer()
                Text(model.t("zones.hint")).font(.callout).foregroundStyle(.secondary)
            }
        }
        .padding(20)
        .frame(width: 520)
    }

    private func row(_ zone: Zone, at date: Date) -> some View {
        let now = model.timeAndOffset(of: zone, at: date)
        return HStack(spacing: 10) {
            Image(systemName: "line.3.horizontal").foregroundStyle(.tertiary)
            Text(zone.displayName)
            Text(zone.timeZone).font(.caption).foregroundStyle(.secondary)
            Spacer()
            Text(now.offset).font(.caption).foregroundStyle(.secondary)
            Text(now.time).monospacedDigit().fontWeight(.medium)
        }
        .padding(.vertical, 2)
    }
}

/// Settings › Updates: automatic checks, check now, and about.
struct UpdatesSettingsView: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        Form {
            Section {
                Toggle(model.t("updates.automatic"), isOn: model.automaticUpdates)
                    .disabled(!model.updatesAvailable)
                LabeledContent(model.t("updates.lastChecked"), value: model.lastCheck)
                HStack {
                    Button(model.t("updates.checkNow")) { model.checkForUpdates() }
                        .disabled(!model.canCheckForUpdates)
                    if !model.updatesAvailable {
                        Text(model.t("updates.unavailable")).font(.callout).foregroundStyle(.secondary)
                    }
                }
            }
            Section {
                HStack(spacing: 14) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .frame(width: 56, height: 56)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.appName).font(.headline)
                        Text(model.t("about.version", ["version": model.version])).foregroundStyle(.secondary)
                        if let url = model.repositoryURL {
                            Link("github.com/\(model.repository)", destination: url)
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 520)
        .fixedSize(horizontal: false, vertical: true)
    }
}
