import SwiftUI

struct IslandLauncherActionView: View {
    let title: String
    let subtitle: String
    let icon: String
    let language: ResolvedLanguage
    let accent: Color
    let isOpening: Bool
    var errorMessage: String? = nil
    var revealsInFinder = false
    var backTitle: String? = nil
    let onConfirm: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            Label(Copy.ready(language), systemImage: "sparkles")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(accent)
                .accessibilityAddTraits(.isHeader)

            HStack(spacing: 11) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(accent)
                    .frame(width: 36, height: 36)
                    .background(accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                    if !subtitle.isEmpty {
                        Text(verbatim: subtitle)
                            .font(.system(size: 11))
                            .foregroundStyle(.white.opacity(0.65))
                            .lineLimit(2)
                            .truncationMode(.middle)
                            .help(subtitle)
                    }
                }
                .accessibilityElement(children: .combine)

                Spacer(minLength: 0)
            }

            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.circle")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.orange)
                    .lineLimit(2)
            }

            HStack(spacing: 8) {
                Text(revealsInFinder ? Copy.revealConfirmation(language) : Copy.confirmation(language))
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.65))
                    .lineLimit(2)
                Spacer(minLength: 4)
                cancelButton
                confirmButton
            }
        }
        .padding(14)
        .frame(maxWidth: 470, alignment: .leading)
        .background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 15))
        .overlay {
            RoundedRectangle(cornerRadius: 15)
                .strokeBorder(.white.opacity(0.12))
                .allowsHitTesting(false)
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var cancelButton: some View {
        Button(action: onCancel) {
            Text(backTitle ?? Copy.cancel(language))
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white.opacity(0.82))
                .padding(.horizontal, 10)
                .frame(minHeight: 28)
                .background(.white.opacity(0.08), in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(isOpening)
        .accessibilityIdentifier("launcher-ai-action-cancel")
    }

    private var confirmButton: some View {
        Button(action: onConfirm) {
            HStack(spacing: 6) {
                if isOpening {
                    ProgressView()
                        .controlSize(.mini)
                        .accessibilityHidden(true)
                } else {
                    Image(systemName: "arrow.up.right")
                        .accessibilityHidden(true)
                }
                Text(isOpening ? Copy.opening(language) : (revealsInFinder ? Copy.reveal(language) : Copy.confirm(language)))
                    .fixedSize()
                if !isOpening {
                    Text("↵")
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .padding(.horizontal, 4)
                        .padding(.vertical, 2)
                        .background(.black.opacity(0.12), in: RoundedRectangle(cornerRadius: 4))
                        .accessibilityHidden(true)
                }
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.black.opacity(0.86))
            .padding(.horizontal, 10)
            .frame(minHeight: 28)
            .background(accent.opacity(isOpening ? 0.6 : 1), in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(isOpening)
        .accessibilityIdentifier("launcher-ai-action-confirm")
    }

    private enum Copy {
        static let ready = LocalizedText("待确认操作", "待確認操作", "Action ready", "確認待ちの操作")
        static let confirmation = LocalizedText(
            "确认后才会打开", "確認後才會開啟", "Opens only after you confirm.", "確認してから開きます"
        )
        static let confirm = LocalizedText("确认打开", "確認開啟", "Confirm open", "開く")
        static let opening = LocalizedText("正在打开…", "正在開啟…", "Opening…", "開いています…")
        static let cancel = LocalizedText("取消", "取消", "Cancel", "キャンセル")
        static let reveal = LocalizedText("在访达显示", "在 Finder 顯示", "Show in Finder", "Finder で表示")
        static let revealConfirmation = LocalizedText("确认后在访达中定位", "確認後在 Finder 中定位", "Reveals the item after you confirm.", "確認後、Finder で項目を表示します")
    }
}
