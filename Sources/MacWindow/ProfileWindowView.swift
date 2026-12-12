import MacWindowCore
import SwiftUI

struct ProfileWindowView: View {
    @ObservedObject var store: ProfileStore
    @ObservedObject var launchAtLogin: LaunchAtLoginManager
    let isAccessibilityTrusted: Bool
    let onOpenAccessibilitySettings: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            headerSection
            Divider()

            if !isAccessibilityTrusted {
                accessibilityBanner
                Divider()
            }

            generalSettingsSection
            Divider()

            List {
                ForEach(Array(store.configuration.items.enumerated()), id: \.element.id) { index, item in
                    ProfileLayoutRow(
                        item: item,
                        isFirst: index == 0,
                        isLast: index == store.configuration.items.count - 1,
                        canDisable: !item.isEnabled || store.configuration.enabledLayouts.count > 1,
                        onToggle: { enabled in
                            store.setEnabled(enabled, for: item.layout)
                        },
                        onMoveUp: {
                            store.moveUp(item.layout)
                        },
                        onMoveDown: {
                            store.moveDown(item.layout)
                        }
                    )
                }
            }
            .listStyle(.inset(alternatesRowBackgrounds: true))

            Divider()
            footerSection
        }
        .frame(width: 480, height: 600)
        .onAppear {
            launchAtLogin.refresh()
        }
    }

    private var headerSection: some View {
        HStack(spacing: 12) {
            LayoutMiniatureView(layout: .leftThird, isActive: true)
                .frame(width: 34, height: 24)

            VStack(alignment: .leading, spacing: 2) {
                Text("Profil einrichten")
                    .font(.headline)
                Text("Nahtlose Fenster-Layouts ohne Abstand und ohne Überlappung.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Text("\(store.configuration.enabledLayouts.count)/\(store.configuration.items.count) aktiv")
                .font(.caption.weight(.medium))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.accentColor.opacity(0.14), in: Capsule())
        }
        .padding(16)
    }

    private var accessibilityBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text("Bedienungshilfen erforderlich")
                    .font(.subheadline.weight(.semibold))
                Text("Aktiviere MacWindow unter Datenschutz & Sicherheit → Bedienungshilfen.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Einstellungen öffnen", action: onOpenAccessibilitySettings)
                .controlSize(.small)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color.orange.opacity(0.10))
    }

    private var generalSettingsSection: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Beim Anmelden starten")
                            .font(.subheadline.weight(.medium))
                        Text("MacWindow automatisch beim Start des Macs öffnen.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { launchAtLogin.isEnabled },
                        set: { launchAtLogin.setEnabled($0) }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                }

                if let statusMessage = launchAtLogin.statusMessage {
                    HStack(spacing: 8) {
                        Text(statusMessage)
                            .font(.caption)
                            .foregroundStyle(.orange)
                        Spacer()
                        if launchAtLogin.requiresApproval {
                            Button("Anmeldeobjekte öffnen") {
                                launchAtLogin.openLoginItemsSettings()
                            }
                            .controlSize(.mini)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)

            Divider()
                .padding(.leading, 16)

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Bezeichnungen in der Leiste anzeigen")
                        .font(.subheadline.weight(.medium))
                    Text("Wenn deaktiviert, werden die Vorschaubilder größer dargestellt.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("", isOn: Binding(
                    get: { store.configuration.showOverlayLabels },
                    set: { store.setShowOverlayLabels($0) }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
    }

    private var footerSection: some View {
        HStack {
            Button("Standard wiederherstellen") {
                store.resetToDefaults()
            }

            Spacer()

            Button("Fertig", action: onClose)
                .keyboardShortcut(.defaultAction)
        }
        .padding(14)
    }
}

private struct ProfileLayoutRow: View {
    let item: ProfileItem
    let isFirst: Bool
    let isLast: Bool
    let canDisable: Bool
    let onToggle: (Bool) -> Void
    let onMoveUp: () -> Void
    let onMoveDown: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            LayoutMiniatureView(layout: item.layout, isActive: item.isEnabled)
                .frame(width: 32, height: 22)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.layout.displayName)
                    .font(.body.weight(.medium))
                    .foregroundStyle(item.isEnabled ? .primary : .secondary)
                Text(item.layout.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            HStack(spacing: 4) {
                Button(action: onMoveUp) {
                    Image(systemName: "chevron.up")
                }
                .buttonStyle(.borderless)
                .disabled(isFirst)
                .help("Nach oben verschieben")

                Button(action: onMoveDown) {
                    Image(systemName: "chevron.down")
                }
                .buttonStyle(.borderless)
                .disabled(isLast)
                .help("Nach unten verschieben")
            }

            Toggle("", isOn: Binding(
                get: { item.isEnabled },
                set: { onToggle($0) }
            ))
            .labelsHidden()
            .toggleStyle(.switch)
            .disabled(!canDisable && item.isEnabled)
        }
        .padding(.vertical, 3)
    }
}

struct LayoutMiniatureView: View {
    let layout: WindowLayout
    let isActive: Bool

    var body: some View {
        GeometryReader { geo in
            let outer = CGRect(origin: .zero, size: geo.size)
            let inner = outer.insetBy(dx: 2.5, dy: 2.5)
            let norm = layout.normalizedTopLeftRect
            let activeRect = CGRect(
                x: inner.minX + norm.origin.x * inner.width,
                y: inner.minY + norm.origin.y * inner.height,
                width: norm.size.width * inner.width,
                height: norm.size.height * inner.height
            )

            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.primary.opacity(0.06))
                    .overlay(
                        RoundedRectangle(cornerRadius: 4)
                            .stroke(Color.primary.opacity(isActive ? 0.40 : 0.20), lineWidth: 1)
                    )

                RoundedRectangle(cornerRadius: 2)
                    .fill(isActive ? Color.accentColor : Color.secondary.opacity(0.45))
                    .frame(width: activeRect.width, height: activeRect.height)
                    .offset(x: activeRect.minX, y: activeRect.minY)
            }
        }
    }
}
