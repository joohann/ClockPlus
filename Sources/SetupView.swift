import SwiftUI

/// State of the first-run setup. Language and zones take effect at once (the setup itself
/// switches language); how to open Clock Plus and login are applied on Done.
@MainActor
final class SetupModel: ObservableObject {
    enum Step: Int { case language = 1, zones, open }
    static let stepCount = 3

    @Published var step: Step = .language
    @Published var query = "" { didSet { updateResults() } }
    @Published private(set) var results: [TimeZoneSearchResult] = []
    @Published var openViaSystemClock = true
    @Published var launchAtLogin = true
    var onDone: () -> Void = {}

    let settings: SettingsModel
    private let search: TimeZoneSearch

    init(settings: SettingsModel, search: TimeZoneSearch) {
        self.settings = settings
        self.search = search
        updateResults()
    }

    func next() {
        if let step = Step(rawValue: step.rawValue + 1) { self.step = step } else { finish() }
    }

    func back() {
        if let step = Step(rawValue: step.rawValue - 1) { self.step = step }
    }

    private func finish() {
        settings.finishSetup(openViaSystemClock: openViaSystemClock)
        settings.setLaunchAtLogin(launchAtLogin)
        onDone()
    }

    private func updateResults() {
        results = Array(search.search(query).prefix(6))
    }
}

/// The setup window: 1. language, 2. time zones, 3. how to open Clock Plus.
struct SetupView: View {
    @ObservedObject var setup: SetupModel
    @ObservedObject var model: SettingsModel

    init(setup: SetupModel) {
        self.setup = setup
        model = setup.settings
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            stepIndicator
            Text(title).font(.title2).fontWeight(.semibold)
            Text(subtitle).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            switch setup.step {
            case .language: languageStep
            case .zones: zonesStep
            case .open: openStep
            }
            HStack {
                Spacer()
                if setup.step != .language {
                    Button(model.t("setup.back")) { setup.back() }
                }
                Button(model.t(setup.step == .open ? "setup.done" : "setup.next")) { setup.next() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 4)
        .padding(.bottom, 20)
        .frame(width: 520)
    }

    private var title: String {
        switch setup.step {
        case .language: return model.t("setup.welcome.title", ["appName": model.appName])
        case .zones: return model.t("setup.zones.title")
        case .open: return model.t("setup.open.title", ["appName": model.appName])
        }
    }

    private var subtitle: String {
        switch setup.step {
        case .language: return model.t("setup.welcome.text")
        case .zones: return model.t("setup.zones.text")
        case .open: return model.t("setup.open.text")
        }
    }

    private var stepIndicator: some View {
        HStack(spacing: 6) {
            ForEach(1...SetupModel.stepCount, id: \.self) { index in
                Capsule()
                    .fill(index == setup.step.rawValue ? Color.accentColor : Color.secondary.opacity(0.3))
                    .frame(width: index == setup.step.rawValue ? 18 : 6, height: 6)
            }
            Text(model.t("setup.step", ["step": "\(setup.step.rawValue)", "count": "\(SetupModel.stepCount)"]))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: Steps

    private var languageStep: some View {
        List(model.catalog.languages, selection: model.languageSelection) { language in
            Text(language.nativeName).tag(language.code)
        }
        .listStyle(.bordered(alternatesRowBackgrounds: false))
        .frame(height: 300)
    }

    private var zonesStep: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField(model.t("addZone.searchPlaceholder"), text: $setup.query)
                .textFieldStyle(.roundedBorder)
            List(setup.results, id: \.self) { result in
                HStack(spacing: 10) {
                    Text(result.name)
                    Text(result.timeZone).font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Text(model.offset(of: result)).font(.caption).foregroundStyle(.secondary)
                    if model.contains(result) {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.accentColor)
                    } else {
                        Button { model.add(result) } label: { Image(systemName: "plus.circle.fill") }
                            .buttonStyle(.borderless)
                            .foregroundStyle(Color.accentColor)
                    }
                }
            }
            .listStyle(.bordered(alternatesRowBackgrounds: false))
            .frame(height: 170)
            Text(model.t("setup.zones.yours")).font(.caption).fontWeight(.semibold).foregroundStyle(.secondary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(Array(model.zones.enumerated()), id: \.offset) { index, zone in
                        HStack(spacing: 4) {
                            Text(zone.displayName)
                            Button { model.removeZone(at: index) } label: { Image(systemName: "xmark") }
                                .buttonStyle(.borderless)
                                .font(.caption2)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color(nsColor: .controlBackgroundColor)))
                        .overlay(Capsule().strokeBorder(Color.secondary.opacity(0.25)))
                    }
                }
            }
            .frame(height: 28)
        }
    }

    private var openStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                card(viaSystemClock: true, title: model.t("setup.open.system"), text: model.t("setup.open.systemText"))
                card(viaSystemClock: false, title: model.t("setup.open.own"),
                     text: model.t("setup.open.ownText", ["appName": model.appName]))
            }
            Toggle(model.t("general.launchAtLogin"), isOn: $setup.launchAtLogin)
        }
    }

    private func card(viaSystemClock: Bool, title: String, text: String) -> some View {
        let selected = setup.openViaSystemClock == viaSystemClock
        return Button { setup.openViaSystemClock = viaSystemClock } label: {
            VStack(alignment: .leading, spacing: 10) {
                MiniMenuBar(highlightTime: viaSystemClock)
                HStack(spacing: 6) {
                    Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                        .foregroundStyle(selected ? Color.accentColor : Color.secondary)
                    Text(title).fontWeight(.medium)
                }
                Text(text).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.secondary.opacity(0.08)))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(selected ? Color.accentColor : .clear, lineWidth: 2))
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .frame(height: 150)
    }
}

/// A small drawing of the right end of the menu bar, for the two choices in the setup.
private struct MiniMenuBar: View {
    let highlightTime: Bool

    var body: some View {
        HStack(spacing: 6) {
            Spacer()
            if !highlightTime {
                Image(systemName: "clock.badge")
                    .padding(.horizontal, 6).padding(.vertical, 3)
                    .background(Capsule().fill(Color.white.opacity(0.25)))
            }
            Text(highlightTime ? "Sun 22 Nov" : "Sun 22 Nov 13:00")
            if highlightTime {
                Text("13:00:08")
                    .padding(.horizontal, 7).padding(.vertical, 3)
                    .background(Capsule().fill(Color.white.opacity(0.25)))
            }
        }
        .font(.system(size: 12, weight: .medium).monospacedDigit())
        .foregroundStyle(.white)
        .padding(.horizontal, 8)
        .frame(height: 28)
        .background(RoundedRectangle(cornerRadius: 6).fill(Color(red: 0.42, green: 0.52, blue: 0.65)))
    }
}
