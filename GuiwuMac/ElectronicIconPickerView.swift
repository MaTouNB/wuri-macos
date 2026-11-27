import SwiftUI

struct ElectronicIconPickerView: View {
    @Environment(\.dismiss) private var dismiss

    @Binding var iconName: String
    @Binding var accent: ItemAccent
    @Binding var category: ItemCategory

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("选择设备图标")
                        .font(.title2.weight(.semibold))
                    Text("使用系统图标，离线可用并随备份保存名称。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button("完成") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }

            HStack(spacing: 16) {
                Picker("分组", selection: $category) {
                    ForEach(ItemCategory.allCases) { category in
                        Text(category.title).tag(category)
                    }
                }
                .frame(width: 190)

                Divider()
                    .frame(height: 24)

                Text("颜色")
                    .foregroundStyle(.secondary)

                ForEach(ItemAccent.allCases) { choice in
                    Button {
                        accent = choice
                    } label: {
                        Circle()
                            .fill(choice.color)
                            .frame(width: 20, height: 20)
                            .overlay {
                                if accent == choice {
                                    Circle()
                                        .stroke(.primary, lineWidth: 2)
                                        .padding(-4)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .help(choice.title)
                    .accessibilityLabel(choice.title)
                }
            }

            ScrollView {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 82), spacing: 12)],
                    spacing: 12
                ) {
                    ForEach(ElectronicIconCatalog.icons(for: category)) { icon in
                        Button {
                            iconName = icon.name
                        } label: {
                            VStack(spacing: 10) {
                                ItemIconView(
                                    iconName: icon.name,
                                    accent: accent,
                                    size: 48
                                )
                                Text(icon.title)
                                    .font(.caption)
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, minHeight: 86)
                            .padding(8)
                            .background(
                                iconName == icon.name
                                    ? accent.color.opacity(0.12)
                                    : GuiwuDesign.secondaryCanvas.opacity(0.35),
                                in: RoundedRectangle(
                                    cornerRadius: GuiwuDesign.cornerRadius,
                                    style: .continuous
                                )
                            )
                            .overlay {
                                RoundedRectangle(
                                    cornerRadius: GuiwuDesign.cornerRadius,
                                    style: .continuous
                                )
                                .stroke(
                                    iconName == icon.name ? accent.color : GuiwuDesign.hairline,
                                    lineWidth: iconName == icon.name ? 2 : 1
                                )
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(2)
            }
        }
        .padding(24)
        .frame(width: 620, height: 520)
        .onChange(of: category) { _, newCategory in
            let categoryIcons = ElectronicIconCatalog.icons(for: newCategory)
            if !categoryIcons.contains(where: { $0.name == iconName }) {
                iconName = categoryIcons.first?.name ?? newCategory.defaultIconName
            }
        }
    }
}
