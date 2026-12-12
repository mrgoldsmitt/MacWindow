import AppKit
import MacWindowCore
import SwiftUI

struct AboutWindowView: View {
    enum Tab: String, CaseIterable, Identifiable {
        case about = "Über"
        case changelog = "Changelog"
        case imprint = "Impressum"

        var id: String { rawValue }
    }

    @State private var selectedTab: Tab

    init(initialTab: Tab = .about) {
        _selectedTab = State(initialValue: initialTab)
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $selectedTab) {
                ForEach(Tab.allCases) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 12)

            Divider()

            ScrollView {
                switch selectedTab {
                case .about:
                    aboutTab
                case .changelog:
                    changelogTab
                case .imprint:
                    imprintTab
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: 490, height: 450)
    }

    private var aboutTab: some View {
        VStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 72, height: 72)

            VStack(spacing: 4) {
                Text(AppMetadata.appName)
                    .font(.title2.bold())
                Text("Version \(AppMetadata.version) (Build \(AppMetadata.buildNumber)) · \(AppMetadata.releaseDate)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Text("Schlichtes, natives Fenster-Management für macOS mit nahtlos aneinander angrenzenden Fenstern ohne Überlappung.")
                .font(.callout)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 16)

            GroupBox {
                VStack(alignment: .leading, spacing: 8) {
                    LabeledContent("Autor") {
                        Text("\(AppMetadata.authorName) (\(AppMetadata.brandName))")
                    }
                    LabeledContent("Lizenz") {
                        Link(AppMetadata.licenseName, destination: AppMetadata.licenseURL)
                    }
                    Text(AppMetadata.licenseSummary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(4)
            }

            HStack(spacing: 14) {
                Link("GitHub", destination: AppMetadata.repositoryURL)
                Link("mrgoldsmitt.work", destination: AppMetadata.websiteURL)
                Link("Telegram", destination: AppMetadata.telegramURL)
            }
            .font(.callout)
            .padding(.top, 4)

            Text(AppMetadata.copyrightNotice)
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(20)
    }

    private var changelogTab: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(AppMetadata.changelog) { entry in
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Version \(entry.version)")
                            .font(.headline)
                        Spacer()
                        Text(entry.date)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    ForEach(entry.items, id: \.self) { item in
                        HStack(alignment: .top, spacing: 8) {
                            Text("•")
                                .foregroundStyle(.secondary)
                            Text(item)
                                .font(.callout)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
            }
        }
        .padding(20)
    }

    private var imprintTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            GroupBox("Impressum & Kontakt (mrgoldsmitt.work)") {
                VStack(alignment: .leading, spacing: 8) {
                    Text(AppMetadata.authorName)
                        .font(.headline)
                    HStack {
                        Text("Telegram:")
                            .foregroundStyle(.secondary)
                        Link(AppMetadata.telegramHandle, destination: AppMetadata.telegramURL)
                    }
                    HStack {
                        Text("GitHub:")
                            .foregroundStyle(.secondary)
                        Link(AppMetadata.githubHandle, destination: AppMetadata.githubURL)
                    }
                    HStack {
                        Text("Website:")
                            .foregroundStyle(.secondary)
                        Link("mrgoldsmitt.work", destination: AppMetadata.websiteURL)
                    }
                    HStack {
                        Text("Repository:")
                            .foregroundStyle(.secondary)
                        Link("github.com/mrgoldsmitt/MacWindow", destination: AppMetadata.repositoryURL)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(6)
            }

            GroupBox("Nutzungsrechte & Lizenz") {
                VStack(alignment: .leading, spacing: 6) {
                    Text(AppMetadata.licenseTitle)
                        .font(.subheadline.weight(.semibold))
                    Text("Das Kopieren und Abändern von MacWindow ist unter Nennung des Autors (Sebastian Schmidt / MrGoldsmitt) ausdrücklich gestattet. Eine kommerzielle Nutzung ist nicht gestattet.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Link("Vollständige Lizenz (CC BY-NC 4.0)", destination: AppMetadata.licenseURL)
                        .font(.callout)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(6)
            }

            Text(AppMetadata.copyrightNotice)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(20)
    }
}
