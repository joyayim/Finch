import SwiftUI

struct NookCardEditControls: View {
    let kind: NookWidgetKind
    let index: Int
    let totalCount: Int
    @Bindable var appState: AppState

    var body: some View {
        ZStack(alignment: .topTrailing) {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color(hex: "#F59E0B").opacity(0.55), lineWidth: 1.2)
                .allowsHitTesting(false)

            HStack(spacing: 3) {
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                        appState.nookWidgetLayout.moveWidget(kind, by: -1)
                    }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundStyle(.white.opacity(index > 0 ? 0.9 : 0.28))
                        .frame(width: 17, height: 17)
                }
                .buttonStyle(.plain)
                .disabled(index == 0)

                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                        appState.nookWidgetLayout.moveWidget(kind, by: 1)
                    }
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundStyle(.white.opacity(index < totalCount - 1 ? 0.9 : 0.28))
                        .frame(width: 17, height: 17)
                }
                .buttonStyle(.plain)
                .disabled(index >= totalCount - 1)

                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                        appState.nookWidgetLayout.removeWidget(kind)
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(.white.opacity(appState.nookWidgetLayout.canRemoveWidget ? 0.92 : 0.28))
                        .frame(width: 17, height: 17)
                        .background(Circle().fill(Color(hex: "#EF4444").opacity(appState.nookWidgetLayout.canRemoveWidget ? 0.72 : 0.18)))
                }
                .buttonStyle(.plain)
                .disabled(!appState.nookWidgetLayout.canRemoveWidget)
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 3)
            .background(Capsule().fill(Color.black.opacity(0.68)))
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 0.5))
            .padding(6)
        }
    }
}

struct NookWorkspaceEditorBar: View {
    @Bindable var appState: AppState

    private var lang: ResolvedLanguage { appState.resolvedLanguage }

    var body: some View {
        let amber = Color(hex: "#F59E0B")
        let inactive = appState.nookWidgetLayout.inactiveWidgets
        let isFull = appState.nookWidgetLayout.activeWidgets.count >= NookWidgetLayout.maxSlots

        HStack(spacing: 8) {
            // Slot count selector (2...6)
            HStack(spacing: 3) {
                Text(resolveNookText(LocalizedText("卡槽", "插槽", "Slots", "スロット"), in: lang))
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.6))
                    .padding(.trailing, 2)

                ForEach(NookWidgetLayout.minSlots...NookWidgetLayout.maxSlots, id: \.self) { count in
                    let isSelected = appState.nookWidgetLayout.maxSlots == count
                    Button {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                            appState.nookWidgetLayout.setMaxSlots(count)
                        }
                    } label: {
                        Text("\(count)")
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(isSelected ? .black : .white.opacity(0.75))
                            .frame(width: 18, height: 18)
                            .background(Circle().fill(isSelected ? amber : Color.white.opacity(0.08)))
                    }
                    .buttonStyle(.plain)
                }
            }

            Rectangle()
                .fill(Color.white.opacity(0.16))
                .frame(width: 1, height: 16)

            // Add inactive widget chips
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 5) {
                    if inactive.isEmpty {
                        Text(resolveNookText(LocalizedText("已全部添加", "已全部加入", "All Added", "すべて追加済み"), in: lang))
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.45))
                    } else if isFull {
                        Text(resolveNookText(LocalizedText("已满 (6/6)", "已滿 (6/6)", "Full (6/6)", "上限 (6/6)"), in: lang))
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.48))
                    } else {
                        ForEach(inactive) { kind in
                            Button {
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                    appState.nookWidgetLayout.addWidget(kind)
                                }
                            } label: {
                                HStack(spacing: 3.5) {
                                    Image(systemName: "plus")
                                        .font(.system(size: 8, weight: .bold))
                                        .foregroundStyle(Color(hex: kind.accentHex))
                                    Image(systemName: kind.iconName)
                                        .font(.system(size: 9, weight: .semibold))
                                        .foregroundStyle(Color(hex: kind.accentHex))
                                    Text(kind.localizedTitle(in: lang))
                                        .font(.system(size: 9.5, weight: .medium))
                                        .foregroundStyle(.white.opacity(0.9))
                                        .lineLimit(1)
                                }
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3.5)
                                .background(Capsule().fill(Color.white.opacity(0.09)))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                    appState.nookWidgetLayout.resetToDefaults()
                }
            } label: {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.76))
                    .frame(width: 22, height: 22)
                    .background(Circle().fill(Color.white.opacity(0.09)))
            }
            .buttonStyle(.plain)
            .help(resolveNookText(LocalizedText("恢复默认布局", "重設預設版面", "Reset Default Layout", "デフォルト配置に戻す"), in: lang))

            Button {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                    appState.isEditingNookWorkspace = false
                }
            } label: {
                HStack(spacing: 3) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 9, weight: .bold))
                    Text(resolveNookText(LocalizedText("完成", "完成", "Done", "完了"), in: lang))
                        .font(.system(size: 10, weight: .bold))
                }
                .foregroundStyle(.black)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(Capsule().fill(amber))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 9)
        .frame(height: 34)
        .background(
            Capsule(style: .continuous)
                .fill(Color.black.opacity(0.55))
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.7)
        )
    }
}
