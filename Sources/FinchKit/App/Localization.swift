import Foundation

public enum AppLanguage: String, CaseIterable, Identifiable, Codable, Sendable {
    case system = "system"
    case zhHans = "zh-Hans"
    case zhHant = "zh-Hant"
    case en = "en"
    case ja = "ja"

    public var id: String { rawValue }

    public func displayName(in lang: ResolvedLanguage) -> String {
        switch self {
        case .system:
            return L10n.languageSystemDefault(lang)
        case .zhHans:
            return "简体中文"
        case .zhHant:
            return "繁體中文"
        case .en:
            return "English"
        case .ja:
            return "日本語"
        }
    }
}

public enum ResolvedLanguage: String, CaseIterable, Identifiable, Codable, Sendable {
    case zhHans = "zh-Hans"
    case zhHant = "zh-Hant"
    case en = "en"
    case ja = "ja"

    public var id: String { rawValue }

    public static func resolve(
        preference: AppLanguage,
        preferredLanguages: [String] = Locale.preferredLanguages
    ) -> ResolvedLanguage {
        switch preference {
        case .zhHans: return .zhHans
        case .zhHant: return .zhHant
        case .en: return .en
        case .ja: return .ja
        case .system:
            for candidate in preferredLanguages {
                let lower = candidate.lowercased().replacingOccurrences(of: "_", with: "-")
                if lower.hasPrefix("zh-hant")
                    || lower.hasPrefix("zh-tw")
                    || lower.hasPrefix("zh-hk")
                    || lower.hasPrefix("zh-mo") {
                    return .zhHant
                }
                if lower.hasPrefix("zh") {
                    return .zhHans
                }
                if lower.hasPrefix("ja") {
                    return .ja
                }
                if lower.hasPrefix("en") {
                    return .en
                }
            }
            return .en
        }
    }

    public var locale: Locale {
        switch self {
        case .zhHans: return Locale(identifier: "zh_Hans_CN")
        case .zhHant: return Locale(identifier: "zh_Hant_TW")
        case .en: return Locale(identifier: "en_US")
        case .ja: return Locale(identifier: "ja_JP")
        }
    }

    public var mondayFirstWeekdaySymbols: [String] {
        switch self {
        case .zhHans, .zhHant:
            return ["一", "二", "三", "四", "五", "六", "日"]
        case .en:
            return ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
        case .ja:
            return ["月", "火", "水", "木", "金", "土", "日"]
        }
    }

    public var colon: String {
        switch self {
        case .en: return ":"
        case .zhHans, .zhHant, .ja: return "："
        }
    }
}

public struct LocalizedText: Sendable {
    public let zhHans: String
    public let zhHant: String
    public let en: String
    public let ja: String

    public init(_ zhHans: String, _ zhHant: String, _ en: String, _ ja: String) {
        self.zhHans = zhHans
        self.zhHant = zhHant
        self.en = en
        self.ja = ja
    }

    public func callAsFunction(_ lang: ResolvedLanguage) -> String {
        switch lang {
        case .zhHans: return zhHans
        case .zhHant: return zhHant
        case .en: return en
        case .ja: return ja
        }
    }
}

public enum L10n {
    private static let lock = NSLock()
    private nonisolated(unsafe) static var _currentLanguage: ResolvedLanguage = ResolvedLanguage.resolve(preference: .system)

    public static var currentLanguage: ResolvedLanguage {
        lock.lock()
        defer { lock.unlock() }
        return _currentLanguage
    }

    public static func setCurrentLanguage(_ lang: ResolvedLanguage) {
        lock.lock()
        _currentLanguage = lang
        lock.unlock()
    }

    public static let launcherTitle = LocalizedText("搜索与启动", "搜尋與啟動", "Search & Launch", "検索と起動")

    // MARK: - General & Language

    public static let languageSystemDefault = LocalizedText(
        "跟随系统",
        "跟隨系統",
        "System Default",
        "システム設定に従う"
    )
    public static let appName = LocalizedText("Finch", "Finch", "Finch", "Finch")
    public static let dynamicIslandName = LocalizedText(
        "Finch 灵动岛",
        "Finch 靈動島",
        "Finch Dynamic Island",
        "Finch ダイナミックアイランド"
    )
    public static let languageLabel = LocalizedText("界面语言", "介面語言", "Language", "言語")

    // MARK: - Status Bar & Context Menu

    public static let menuToggleIsland = LocalizedText(
        "展开 / 收起灵动岛",
        "展開 / 收合靈動島",
        "Toggle Dynamic Island",
        "アイランドを表示 / 非表示"
    )
    public static let menuExpandFinch = LocalizedText("展开 Finch", "展開 Finch", "Expand Finch", "Finch を展開")
    public static let menuCollapseFinch = LocalizedText("收起 Finch", "收合 Finch", "Collapse Finch", "Finch を折りたたむ")
    public static let menuMaterialTheme = LocalizedText("切换视觉材质", "切換視覺材質", "Material Theme", "マテリアルテーマ")
    public static let menuVisualMaterial = LocalizedText("视觉材质", "視覺材質", "Material", "マテリアル")
    public static let menuCompactStyle = LocalizedText("收起态样式", "收合態樣式", "Compact Style", "コンパクトスタイル")
    public static let menuDemoActivities = LocalizedText("触发实时活动演示", "觸發即時動態示範", "Demo Live Activities", "ライブアクティビティのデモ")
    public static let menuDemoActivitiesShort = LocalizedText("演示实时活动", "示範即時動態", "Demo Activities", "デモアクティビティ")
    public static let menuDemoApproval = LocalizedText("模拟 Claude Code 审批", "模擬 Claude Code 審批", "Simulate Claude Code Approval", "Claude Code 承認をテスト")
    public static let menuDemoMeeting = LocalizedText("模拟会议入会提醒", "模擬會議入會提醒", "Simulate Meeting Reminder", "会議リマインダーをテスト")
    public static let menuDemoFile = LocalizedText("模拟文件收纳提醒", "模擬檔案收納提醒", "Simulate File Drop Toast", "ファイル追加通知をテスト")
    public static let menuLockOpen = LocalizedText("锁定展开状态", "鎖定展開狀態", "Lock Expanded State", "展開状態を固定")
    public static let menuHoverPreview = LocalizedText("鼠标悬停自动预览", "滑鼠懸停自動預覽", "Preview on Hover", "ホバー時にプレビュー")
    public static let menuSettings = LocalizedText("Finch 设置…", "Finch 設定…", "Finch Settings…", "Finch 設定…")
    public static let menuQuit = LocalizedText("退出 Finch", "結束 Finch", "Quit Finch", "Finch を終了")

    // MARK: - Island Tabs

    public static let tabFinch = LocalizedText("Finch", "Finch", "Finch", "Finch")
    public static let tabLyrics = LocalizedText("歌词", "歌詞", "Lyrics", "歌詞")
    public static let tabCalendar = LocalizedText("日历", "行事曆", "Calendar", "カレンダー")
    public static let tabTray = LocalizedText("文件仓", "抽屜", "Tray", "トレイ")
    public static let tabPrompter = LocalizedText("提词器", "提詞機", "Prompter", "プロンプター")
    public static let tabWidgets = LocalizedText("小组件", "小工具", "Widgets", "ウィジェット")
    public static let tabAgents = LocalizedText("AI 代理", "AI 代理", "Agents", "AI エージェント")
    public static let tabMirror = LocalizedText("镜子", "鏡子", "Mirror", "ミラー")
    public static let actionCollapse = LocalizedText("收起", "收合", "Collapse", "閉じる")

    // MARK: - Material Themes & Compact Styles

    public static let themeLiquidGlass = LocalizedText("Liquid Glass", "Liquid Glass", "Liquid Glass", "Liquid Glass")
    public static let themeClearGlass = LocalizedText("通透玻璃", "通透玻璃", "Clear Glass", "クリアガラス")
    public static let themeProledBlack = LocalizedText("原生纯黑", "原生純黑", "Native Black", "ピュアブラック")

    public static let themeLiquidGlassDesc = LocalizedText(
        "上方深邃纯黑，底部液态玻璃折射壁纸",
        "上方深邃純黑，底部液態玻璃折射桌布",
        "Deep black top fading into translucent Liquid Glass along the bottom edge.",
        "上部は深いブラック、下部は壁紙を透過するリキッドガラス質感。"
    )
    public static let themeClearGlassDesc = LocalizedText(
        "高透光学玻璃，轻盈悬浮质感",
        "高透光學玻璃，輕盈懸浮質感",
        "High-clarity optical glass with a light floating feel.",
        "透明度の高い光学ガラスで軽やかな浮遊感を表現。"
    )
    public static let themeProledBlackDesc = LocalizedText(
        "100% 原生纯黑与 0.75pt 细边",
        "100% 原生純黑與 0.75pt 細邊",
        "Pure #000000 black with a crisp 0.75pt hairline border.",
        "純粋なブラックと繊細な 0.75pt ボーダー。"
    )

    public static let compactCompanionPill = LocalizedText("双岛伴生", "雙島伴生", "Twin Pills", "ツインピル")
    public static let compactMergedWings = LocalizedText("一体融黑", "一體融黑", "Merged Wings", "一体ウイング")
    public static let compactStealth = LocalizedText("极简隐形", "極簡隱形", "Stealth", "ステルス")

    public static let compactCompanionDesc = LocalizedText(
        "在原生灵动岛左右两侧显示独立胶囊，绝不遮挡中心区域",
        "在原生靈動島左右兩側顯示獨立膠囊，絕不遮擋中心區域",
        "Independent pills flanking the native cutout without overlap.",
        "ネイティブノッチの両側に独立したピルを配置。"
    )
    public static let compactMergedDesc = LocalizedText(
        "左右双翼与原生黑框无缝融合为一体长条",
        "左右雙翼與原生黑框無縫融合為一體長條",
        "Seamless black bar extending evenly from both sides of the notch.",
        "ノッチの両側にシームレスにつながるブラックバー。"
    )
    public static let compactStealthDesc = LocalizedText(
        "平时保持隐藏，仅在悬停或有实时活动时显现",
        "平時保持隱藏，僅在懸停或有即時動態時顯現",
        "Stays hidden until hovered or an urgent live activity appears.",
        "通常は非表示、ホバーや通知時のみ表示。"
    )

    // MARK: - Fullscreen & Media Source Enums

    public static let fullscreenNotched = LocalizedText(
        "仅在灵动岛/刘海屏幕",
        "僅在瀏海/靈動島螢幕",
        "On notched screens",
        "ノッチ搭載画面のみ"
    )
    public static let fullscreenAll = LocalizedText("所有屏幕", "所有螢幕", "On all screens", "すべての画面")
    public static let fullscreenNever = LocalizedText("全屏时隐藏", "全螢幕時隱藏", "Hide in fullscreen", "フルスクリーン時は非表示")

    public static let mediaSourceSystem = LocalizedText("自动（系统）", "系統自動", "System", "システム（自動）")
    public static let mediaSourceSpotify = LocalizedText("Spotify", "Spotify", "Spotify", "Spotify")
    public static let mediaSourceAppleMusic = LocalizedText("Apple Music", "Apple Music", "Apple Music", "Apple Music")

    // MARK: - Finch Widget Titles

    public static let widgetCalendar = LocalizedText("日历与会议", "行事曆與會議", "Calendar & Meetings", "カレンダーと会議")
    public static let widgetPomodoro = LocalizedText("番茄钟专注", "番茄鐘專注", "Pomodoro Focus", "ポモドーロ")
    public static let widgetTodos = LocalizedText("快捷待办", "快捷待辦", "Quick To-Dos", "クイック ToDo")
    public static let widgetNotes = LocalizedText("随手记", "隨手記", "Quick Notes", "クイックメモ")
    public static let widgetShortcuts = LocalizedText("快捷指令", "捷徑指令", "Shortcuts", "ショートカット")

    // MARK: - Settings Tabs (Toolbar & Window Titles)

    public static let settingsTabGeneralShort = LocalizedText("通用", "一般", "General", "一般")
    public static let settingsTabLiquidShort = LocalizedText("Liquid", "Liquid", "Liquid", "Liquid")
    public static let settingsTabGesturesShort = LocalizedText("手势", "手勢", "Gestures", "ジェスチャ")
    public static let settingsTabLiveShort = LocalizedText("实时动态", "即時動態", "Live", "ライブ")
    public static let settingsTabFinchShort = LocalizedText("Finch", "Finch", "Finch", "Finch")
    public static let settingsTabTrayShort = LocalizedText("文件仓", "抽屜", "Tray", "トレイ")
    public static let settingsTabDropZoneShort = LocalizedText("拖放区", "拖放區", "Drop Zone", "ドロップ")
    public static let settingsTabAgentsShort = LocalizedText("AI 代理", "AI 代理", "Agents", "AI")
    public static let settingsTabPermissionsShort = LocalizedText("授权", "授權", "Access", "権限")
    public static let settingsTabAboutShort = LocalizedText("关于", "關於", "About", "情報")

    public static let settingsTabGeneralTitle = LocalizedText("通用", "一般", "General", "一般")
    public static let settingsTabLiquidTitle = LocalizedText("Liquid 外观与形态", "Liquid 外觀與形態", "Liquid Appearance", "Liquid 外観")
    public static let settingsTabGesturesTitle = LocalizedText("手势与触控", "手勢與觸控", "Gestures & Touch", "ジェスチャとタッチ")
    public static let settingsTabLiveTitle = LocalizedText("实时动态", "即時動態", "Live Activities", "ライブアクティビティ")
    public static let settingsTabFinchTitle = LocalizedText("Finch 工作台", "Finch 工作台", "Finch Workspace", "Finch ワークスペース")
    public static let settingsTabTrayTitle = LocalizedText("文件仓与剪贴板", "抽屜與剪貼簿", "Tray & Clipboard", "トレイとクリップボード")
    public static let settingsTabDropZoneTitle = LocalizedText("拖放区", "拖放區", "Drop Zone", "ドロップゾーン")
    public static let settingsTabAgentsTitle = LocalizedText("AI 代理桥接", "AI 代理橋接", "AI Agent Bridge", "AI エージェント連携")
    public static let settingsTabPermissionsTitle = LocalizedText("系统授权与隐私", "系統授權與隱私", "Permissions & Privacy", "権限とプライバシー")
    public static let settingsTabAboutTitle = LocalizedText("关于 Finch", "關於 Finch", "About Finch", "Finch について")

    // MARK: - Settings: General Tab

    public static let settingsLaunchAtLogin = LocalizedText("登录时启动", "登入時啟動", "Launch at login", "ログイン時に起動")
    public static let settingsShowMenuBarIcon = LocalizedText("显示菜单栏图标", "顯示選單列圖示", "Show menu bar icon", "メニューバーアイコンを表示")
    public static let settingsShowInFullscreen = LocalizedText("全屏显示", "全螢幕顯示", "Show in fullscreen", "フルスクリーン表示")
    public static let settingsMediaSource = LocalizedText("媒体来源", "媒體來源", "Media source", "メディアソース")
    public static let settingsSectionNotch = LocalizedText("灵动岛", "瀏海", "Dynamic Island", "ノッチ / アイランド")
    public static let settingsPreferRoundButtons = LocalizedText("优先使用圆形按钮", "優先使用圓形按鈕", "Prefer round buttons", "丸いボタンを優先")
    public static let settingsPreferRoundButtonsCaption = LocalizedText(
        "按钮使用胶囊圆角样式，而非圆角矩形。",
        "按鈕使用膠囊圓角樣式，而非圓角矩形。",
        "Use capsules instead of rounded rectangles for buttons.",
        "角丸長方形ではなくカプセル形状のボタンを使用します。"
    )
    public static let settingsAlwaysOpenOnHover = LocalizedText("悬停时始终打开", "懸停時始終打開", "Always open on hover", "ホバー時に常に開く")
    public static let settingsAlwaysOpenOnHoverCaption = LocalizedText(
        "开启后鼠标移入顶部双翼自动弹出预览，关闭后仅通过点击/下拉展开。",
        "開啟後滑鼠移入頂部雙翼自動彈出預覽，關閉後僅透過點擊/下拉展開。",
        "Automatically reveal the preview card when hovering over the island wings.",
        "ウイングにポインターを合わせると自動でプレビューを表示します。"
    )
    public static let settingsDisableHaptics = LocalizedText("关闭触觉反馈", "關閉觸覺回饋", "Disable haptic feedback", "触覚フィードバックを無効にする")
    public static let settingsSectionTyping = LocalizedText("输入时", "輸入時", "When typing", "入力中")
    public static let settingsPreventCloseTyping = LocalizedText(
        "防止鼠标移开时关闭",
        "防止滑鼠移開時關閉",
        "Prevent closing on mouse leave",
        "ポインター移動で閉じない"
    )
    public static let settingsLockWhileTyping = LocalizedText(
        "输入时锁定展开",
        "輸入時鎖定展開",
        "Lock open while typing",
        "入力中は展開状態を固定"
    )
    public static let settingsWidgetMargin = LocalizedText("小组件边距", "小工具邊距", "Widget margin", "ウィジェット余白")
    public static let settingsNotchFineTune = LocalizedText("灵动岛微调", "靈動島微調", "Island fine tune", "アイランド微調整")
    public static let settingsNotchFineTuneCaption = LocalizedText(
        "Finch 会自动检测屏幕物理切口尺寸，但不同分辨率下可能存在细微偏差。你可以在此微调宽度与垂直位置。",
        "Finch 會自動偵測螢幕物理切口尺寸，但不同解析度下可能存在細微偏差。你可以在此微調寬度與垂直位置。",
        "Finch tries its best to detect your cutout size, though it can be slightly off. Fine-tune width and vertical offset here.",
        "Finch は物理ノッチサイズを自動検出しますが、わずかな誤差が生じる場合があります。幅と高さを微調整できます。"
    )
    public static let settingsWidth = LocalizedText("宽度", "寬度", "Width", "幅")
    public static let settingsHeight = LocalizedText("高度", "高度", "Height", "高さ")
    public static let settingsVirtualIslandLabel = LocalizedText(
        "虚拟灵动岛 (无切口屏幕)",
        "偽瀏海 (無瀏海螢幕)",
        "Virtual notch (non-notched)",
        "仮想ノッチ (非搭載画面)"
    )
    public static let settingsEnable = LocalizedText("启用", "啟用", "Enable", "有効にする")
    public static let settingsTransparentVirtual = LocalizedText("透明虚拟灵动岛", "透明偽瀏海", "Transparent virtual notch", "透明な仮想ノッチ")
    public static let settingsTransparentVirtualCaption = LocalizedText(
        "仅在鼠标悬停时显示。",
        "僅在滑鼠懸停時顯示。",
        "Only visible when hovering with the pointer.",
        "ポインターを合わせたときのみ表示します。"
    )
    public static let settingsSectionOther = LocalizedText("其他", "其他", "Other", "その他")
    public static let settingsShowcaseMode = LocalizedText("展示模式", "展示模式", "Showcase mode", "ショーケースモード")
    public static let settingsShowcaseModeCaption = LocalizedText(
        "在无外部播放、会议或 AI 代理时展示示例数据，方便屏幕录制与功能预览。",
        "在無外部播放、會議或 AI 代理時展示範例資料，方便螢幕錄影與功能預覽。",
        "Display sample music, meetings, and AI agent sessions when no live data is active—ideal for demos and screen recording.",
        "再生中の音楽や会議がない場合にサンプルデータを表示します。画面収録やデモに便利です。"
    )
    public static let settingsResetAll = LocalizedText("重置所有设置", "重置所有設置", "Reset All Settings", "すべての設定をリセット")
    public static let settingsResetDoneTitle = LocalizedText("已重置所有设置", "已重置所有設置", "Settings Reset", "設定をリセットしました")
    public static let settingsResetDoneSubtitle = LocalizedText("已恢复默认外观与交互参数", "已恢復預設外觀與互動參數", "Default appearance and gesture preferences restored.", "外観と操作設定を初期状態に戻しました。")
    public static let settingsResetConfirmTitle = LocalizedText("确定要重置所有设置？", "確定要重置所有設置？", "Reset all settings?", "すべての設定をリセットしますか？")
    public static let settingsResetConfirmMessage = LocalizedText(
        "所有外观、微调偏移、手势与显示偏好将恢复为默认值。你的个人待办、讲稿与文件仓不会被删除。",
        "所有外觀、微調偏移、手勢與顯示偏好將恢復為預設值。你的個人待辦、講稿與抽屜檔案不會被刪除。",
        "Appearance, geometry offsets, gestures, and display preferences will return to defaults. Your to-dos, scripts, and tray files will not be deleted.",
        "外観、サイズ微調整、ジェスチャ設定が初期化されます。ToDo・台本・トレイのファイルは削除されません。"
    )
    public static let actionCancel = LocalizedText("取消", "取消", "Cancel", "キャンセル")
    public static let actionReset = LocalizedText("重置", "重置", "Reset", "リセット")

    // MARK: - Settings: Liquid Tab

    public static let settingsPreview = LocalizedText("实时预览", "即時預覽", "Preview", "プレビュー")
    public static let settingsThemeLabel = LocalizedText("材质主题", "材質主題", "Material theme", "マテリアル")
    public static let settingsCompactStyleLabel = LocalizedText("收起态形态", "收合態形態", "Compact style", "コンパクト形態")
    public static let settingsFloatingDock = LocalizedText("底部导航栏", "底部導覽列", "Floating dock", "フローティングドック")
    public static let settingsShowMirrorInDock = LocalizedText("在底部导航栏显示镜子快捷按钮", "在底部導覽列顯示鏡子快捷按鈕", "Show Mirror button in dock", "ドックにミラーボタンを表示")
    public static let settingsShowSettingsInDock = LocalizedText("在底部导航栏显示设置快捷按钮", "在底部導覽列顯示設定快捷按鈕", "Show Settings button in dock", "ドックに設定ボタンを表示")
    public static let settingsDockMagnification = LocalizedText("鼠标悬停放大效果 (Mac Dock 风格)", "滑鼠懸停放大效果 (Mac Dock 風格)", "Magnification on pointer hover", "ポインターホバー時に拡大 (Mac Dock 風)")
    public static let settingsDockSize = LocalizedText("底部栏大小：", "底部列大小：", "Dock size:", "ドックのサイズ：")
    public static let settingsDockAutoHide = LocalizedText("自动隐藏和显示底部导航栏", "自動隱藏與顯示底部導覽列", "Automatically hide and show dock", "ドックを自動的に非表示")
    public static let settingsDockItemsOrder = LocalizedText("底部栏项目与顺序", "底部列項目與順序", "Dock items & order", "ドック項目と並び順")
    public static let dockSettingsTooltip = LocalizedText("设置", "設定", "Settings", "設定")
    public static let dockOpenItem = LocalizedText("打开", "開啟", "Open", "開く")
    public static let dockRemoveFromDock = LocalizedText("从底部栏移除", "從底部列移除", "Remove from Dock", "ドックから削除")
    public static let dockHideMirror = LocalizedText("隐藏镜子快捷按钮", "隱藏鏡子快捷按鈕", "Hide Mirror Button", "ミラーボタンを非表示")
    public static let dockHideSettings = LocalizedText("隐藏设置快捷按钮", "隱藏設定快捷按鈕", "Hide Settings Button", "設定ボタンを非表示")
    public static let dockCustomizeMenu = LocalizedText("自定义底部导航栏…", "自訂底部導覽列…", "Customize Dock…", "ドックをカスタマイズ…")
    public static let dockFinishCustomize = LocalizedText("完成", "完成", "Done", "完了")
    public static let dockResetDefault = LocalizedText("恢复默认底部栏", "恢復預設底部列", "Reset Dock to Default", "標準のドックに戻す")
    public static let dockPreferencesMenu = LocalizedText("底部导航栏偏好设置…", "底部導覽列偏好設定…", "Dock Preferences…", "ドック環境設定…")
    public static let dockCustomizeTitle = LocalizedText("自定义底部导航栏", "自訂底部導覽列", "Customize Floating Dock", "ドックをカスタマイズ")
    public static let dockCustomizeHint = LocalizedText(
        "点击图标添加或移除，在底部栏左右拖动图标可自由排序",
        "點擊圖示加入或移除，在底部列左右拖動圖示可自由排序",
        "Click items to add or remove, and drag icons on the Dock to reorder",
        "クリックで追加・削除、ドック上のドラッグで並び替え"
    )
    public static let settingsDynamicWingShrink = LocalizedText(
        "配合原生灵动岛动态缩放左右双翼",
        "配合原生靈動島動態縮放左右雙翼",
        "Dynamically shrink wings when native island expands",
        "ネイティブアイランド拡大時に左右ウイングを自動縮小"
    )
    public static let settingsDynamicWingShrinkCaption = LocalizedText(
        "当系统灵动岛播放音乐、使用麦克风或鼠标移入原生灵动岛时，自动加宽中心避让区并将左右双翼缩小为紧凑图标。",
        "當系統靈動島播放音樂、使用麥克風或滑鼠移入原生靈動島時，自動加寬中心避讓區並將左右雙翼縮小為緊湊圖示。",
        "Automatically widens center clearance and compacts both left and right wings into sleek icon pills when system media or mic is active.",
        "音楽再生やマイク使用などでシステムアイランドが広がると、中央間隔を広げて左右ウイングをコンパクト化します。"
    )
    public static let settingsSampleTrack = LocalizedText("正在播放", "正在播放", "Now Playing", "再生中")

    // MARK: - Settings: Gestures Tab

    public static let settingsHoverDelay = LocalizedText("悬停触发延迟", "懸停觸發延遲", "Hover delay", "ホバー遅延")
    public static let settingsHoverOpensWorkspace = LocalizedText(
        "悬停直接丝滑展开完整工作台",
        "懸停直接絲滑展開完整工作台",
        "Expand full workspace directly on hover",
        "ホバーでワークスペースを直接展開"
    )
    public static let settingsHoverOpensWorkspaceCaption = LocalizedText(
        "移入灵动岛时像原生灵动岛一样直接展开对应面板，移开鼠标自动收回；关闭则仅弹出轻量预览卡。",
        "移入靈動島時像原生靈動島一樣直接展開對應面板，移開滑鼠自動收回；關閉則僅彈出輕量預覽卡。",
        "Fluidly blooms into the full island on pointer hover and retracts on mouse leave, matching native Dynamic Island behavior.",
        "ポインターを合わせるとネイティブのように滑らかに展開し、離れると自動で折りたたみます。"
    )
    public static let settingsSwipeGestures = LocalizedText("触控与滑动手势", "觸控與滑動手勢", "Swipe gestures", "スワイプジェスチャ")
    public static let settingsPullDownExpand = LocalizedText("从灵动岛下方下拉展开", "從靈動島下方下拉展開", "Pull down below island to expand", "下にスワイプして展開")
    public static let settingsSwipeUpCollapse = LocalizedText("展开态上滑收起", "展開態上滑收合", "Swipe up to collapse", "上にスワイプして折りたたむ")
    public static let settingsHorizontalSwipeTabs = LocalizedText("左右横滑切换工作台标签", "左右橫滑切換工作台分頁", "Swipe horizontally to switch tabs", "左右スワイプでタブを切り替え")
    public static let settingsHapticsFeedback = LocalizedText("触觉反馈", "觸覺回饋", "Haptics", "触覚フィードバック")
    public static let settingsEnableHaptics = LocalizedText("启用触控与交互触觉反馈", "啟用觸控與互動觸覺回饋", "Enable haptic feedback for interactions", "操作時の触覚フィードバックを有効にする")
    public static let settingsHardwareStatus = LocalizedText("硬件检测", "硬體偵測", "Display calibration", "ディスプレイ検出")
    public static let settingsDirectTouchReady = LocalizedText("多点触控已就绪", "多點觸控已就緒", "Multi-touch ready", "マルチタッチ対応")
    public static let settingsPointerMode = LocalizedText("键鼠模式", "鍵鼠模式", "Pointer & keyboard", "ポインター / キーボード")

    // MARK: - Settings: Live Activities Tab

    public static let settingsLyricsLayout = LocalizedText("歌词默认视图", "歌詞預設檢視", "Lyrics default view", "歌詞デフォルト表示")
    public static let settingsLyricsImmersive = LocalizedText("沉浸卡拉 OK 歌词", "沉浸卡拉 OK 歌詞", "Immersive karaoke", "没入型カラオケ歌詞")
    public static let settingsLyricsSplit = LocalizedText("分栏播控与歌词", "分欄播控與歌詞", "Split player & lyrics", "プレーヤー + 歌詞分割")
    public static let settingsMeetingLeadTime = LocalizedText("会议提醒提前量", "會議提醒提前量", "Meeting alert lead", "会議リマインダー通知")
    public static let settingsMeetingLeadCaption = LocalizedText(
        "会议开始前多少分钟在灵动岛双翼展示倒计时与一键入会。",
        "會議開始前多少分鐘在靈動島雙翼展示倒數與一鍵入會。",
        "How many minutes before a meeting to display its wing countdown pill.",
        "会議開始の何分前からアイランドにカウントダウンを表示するか設定します。"
    )
    public static let settingsQuickTest = LocalizedText("即时体验", "即時體驗", "Quick preview", "プレビュー実行")
    public static let settingsTestApproval = LocalizedText("模拟 AI 审批", "模擬 AI 審批", "Simulate AI Approval", "AI 承認をテスト")
    public static let settingsTestMeeting = LocalizedText("模拟会议提醒", "模擬會議提醒", "Simulate Meeting", "会議通知をテスト")
    public static let settingsTestFile = LocalizedText("模拟文件收纳", "模擬檔案收納", "Simulate File Drop", "ファイル通知をテスト")

    // MARK: - Settings: Finch Tab

    public static let settingsEnabledWidgets = LocalizedText("工作台模块", "工作台模組", "Enabled modules", "表示モジュール")
    public static let settingsPrompter = LocalizedText("提词器", "提詞機", "Prompter", "プロンプター")
    public static let settingsPrompterCountdown = LocalizedText("开始前显示 3 秒倒计时", "開始前顯示 3 秒倒數", "3-second countdown before scrolling", "開始前に 3 秒カウントダウン")
    public static let settingsPrompterFontSize = LocalizedText("默认字号", "預設字級", "Default font size", "既定フォントサイズ")
    public static let settingsMirrorRingLight = LocalizedText("镜子默认补光环", "鏡子預設補光環", "Default ring light", "既定リングライト")

    // MARK: - Settings: Tray Tab

    public static let settingsTrayDefaultView = LocalizedText("默认子视图", "預設子檢視", "Default sub-view", "既定サブビュー")
    public static let settingsFilePockets = LocalizedText("文件口袋", "檔案口袋", "File Pockets", "ファイルポケット")
    public static let settingsClipboardHistory = LocalizedText("剪贴板历史", "剪貼簿歷史", "Clipboard History", "クリップボード履歴")
    public static let settingsActivePockets = LocalizedText("当前口袋", "目前口袋", "Current pockets", "ポケット管理")
    public static let settingsClearCurrentPocket = LocalizedText("清空当前口袋", "清空目前口袋", "Clear Current Pocket", "現在のポケットを空にする")
    public static let settingsClipboardMonitor = LocalizedText("剪贴板监控", "剪貼簿監控", "Clipboard monitoring", "クリップボード監視")
    public static let settingsEnableClipboardMonitor = LocalizedText("自动记录复制的文本、链接与文件路径", "自動記錄複製的文字、連結與檔案路徑", "Automatically record copied text, links, and files", "コピーしたテキスト・リンク・ファイルを自動記録")
    public static let settingsClearUnpinnedHistory = LocalizedText("清理未置顶记录", "清理未釘選記錄", "Clear Unpinned History", "ピン留め以外を消去")

    // MARK: - Settings: Drop Zone Tab

    public static let settingsDragBehavior = LocalizedText("呼出方式", "呼出方式", "Activation", "起動方法")
    public static let settingsDragToTop = LocalizedText("拖拽文件至屏幕顶部时自动展开", "拖曳檔案至螢幕頂部時自動展開", "Expand when dragging near top edge", "画面上端へのドラッグで自動展開")
    public static let settingsShakeToOpen = LocalizedText("拖拽时轻摇鼠标呼出文件仓", "拖曳時輕搖滑鼠呼出抽屜", "Shake pointer while dragging to summon", "ドラッグ中にカーソルを振って呼び出す")
    public static let settingsShakeCaption = LocalizedText(
        "在任意应用内拖动文件时左右快速晃动 3 次，无需移至顶部即可就地接收。",
        "在任意應用程式內拖曳檔案時左右快速晃動 3 次，無需移至頂部即可就地接收。",
        "Quickly shake the pointer left and right while dragging a file anywhere on screen.",
        "ファイルをドラッグ中にカーソルを左右に素早く振るとトレイが開きます。"
    )
    public static let settingsSupportedFormats = LocalizedText("本地格式转换", "本地格式轉換", "Local conversions", "ローカル変換対応")
    public static let settingsFormatsImages = LocalizedText("图像：PNG / JPG / WEBP / HEIC / TIFF → PNG、JPG、PDF", "圖像：PNG / JPG / WEBP / HEIC / TIFF → PNG、JPG、PDF", "Images: PNG / JPG / WEBP / HEIC / TIFF → PNG, JPG, PDF", "画像：PNG / JPG / WEBP / HEIC / TIFF → PNG・JPG・PDF")
    public static let settingsFormatsText = LocalizedText("文本：TXT / MD / JSON / Swift / Py 等 → PDF", "文字：TXT / MD / JSON / Swift / Py 等 → PDF", "Text & Code: TXT / MD / JSON / Swift / Py → PDF", "テキスト：TXT / MD / JSON / Swift / Py → PDF")
    public static let settingsFormatsVideo = LocalizedText("视频：MOV / MP4 / M4V → M4A、MP4", "影片：MOV / MP4 / M4V → M4A、MP4", "Video: MOV / MP4 / M4V → M4A, MP4", "動画：MOV / MP4 / M4V → M4A・MP4")

    // MARK: - Settings: AI Agents Tab

    public static let settingsBridgeStatus = LocalizedText("本地桥接服务", "本地橋接服務", "Local bridge", "ローカルブリッジ")
    public static let settingsBridgeRunning = LocalizedText("运行中", "運行中", "Running", "稼働中")
    public static let settingsBridgeStopped = LocalizedText("未启动", "未啟動", "Stopped", "停止中")
    public static let settingsAdvancedTelemetry = LocalizedText("高级模式", "進階模式", "Advanced mode", "詳細モード")
    public static let settingsAdvancedTelemetryToggle = LocalizedText("显示 PID、CPU 占用与 Token 统计", "顯示 PID、CPU 佔用與 Token 統計", "Show PID, CPU, and token telemetry", "PID・CPU・トークン統計を表示")
    public static let settingsDetectedTools = LocalizedText("已检测工具", "已偵測工具", "Detected tools", "検出されたツール")
    public static let settingsNoDetectedTools = LocalizedText("当前未检测到运行中的 AI 编程工具", "目前未偵測到運行中的 AI 程式設計工具", "No local AI coding tools detected.", "実行中の AI コーディングツールはありません。")
    public static let settingsRefreshNow = LocalizedText("刷新检测", "重新整理", "Refresh", "再スキャン")
    public static let settingsHookSnippet = LocalizedText("接入命令", "接入指令", "Hook command", "フックコマンド")
    public static let settingsCopyHook = LocalizedText("复制接入命令", "複製接入指令", "Copy Hook Command", "コマンドをコピー")
    public static let settingsCopiedHook = LocalizedText("已复制脚本", "已複製腳本", "Copied!", "コピーしました")

    // MARK: - Settings: Permissions Tab

    public static let permCalendar = LocalizedText("日历", "行事曆", "Calendar", "カレンダー")
    public static let permCalendarDesc = LocalizedText("读取即将开始的会议并提供一键入会按钮", "讀取即將開始的會議並提供一鍵入會按鈕", "Read upcoming meetings and offer one-click join links.", "次の会議を読み取り、ワンクリック参加ボタンを表示します。")
    public static let permReminders = LocalizedText("提醒事项", "提醒事項", "Reminders", "リマインダー")
    public static let permRemindersDesc = LocalizedText("在 Finch 小组件中一键同步未完成待办", "在 Finch 小工具中一鍵同步未完成待辦", "Sync incomplete reminders into the quick to-do list.", "未完了のリマインダーを ToDo リストに同期します。")
    public static let permCamera = LocalizedText("摄像头", "攝影機", "Camera", "カメラ")
    public static let permCameraDesc = LocalizedText("仅在停留在「镜子」页时启用前置镜头镜像", "僅在停留在「鏡子」頁時啟用前鏡頭鏡像", "Used only while the Mirror tab is open; stops immediately on exit.", "ミラータブ表示中のみ起動し、離れると即座に停止します。")
    public static let permMicrophone = LocalizedText("麦克风", "麥克風", "Microphone", "マイク")
    public static let permMicrophoneDesc = LocalizedText("仅在提词器开启「语音跟随」时分析音量起伏，不录音", "僅在提詞機開啟「語音跟隨」時分析音量起伏，不錄音", "Analyzes live input level for prompter scrolling; never records audio.", "プロンプターの音声追従時のみ音量を解析（録音しません）。")
    public static let permAutomation = LocalizedText("自动化 (音乐控制)", "自動化 (音樂控制)", "Automation", "オートメーション")
    public static let permAutomationDesc = LocalizedText("与 Spotify / Apple Music 同步曲目信息及调节音量", "與 Spotify / Apple Music 同步曲目資訊及調節音量", "Controls Spotify / Apple Music playback and volume sliders.", "Spotify / Apple Music の再生状態や音量を連携します。")
    public static let permAuthorized = LocalizedText("已授权", "已授權", "Authorized", "許可済み")
    public static let permDenied = LocalizedText("未授权", "未授權", "Denied", "未許可")
    public static let permNotDetermined = LocalizedText("未请求", "未請求", "Not requested", "未確認")
    public static let permOnDemand = LocalizedText("按需请求", "按需請求", "On demand", "必要時に確認")
    public static let permAuthorize = LocalizedText("授权", "授權", "Authorize", "許可する")
    public static let permOpenSettings = LocalizedText("系统设置", "系統設定", "System Settings", "システム設定")
    public static let permPrivacyBanner = LocalizedText(
        "工作台数据保存在本机，无账号或遥测；歌词和专辑封面查询需要联网。",
        "工作台資料儲存在本機，無帳號或遙測；歌詞和專輯封面查詢需要連線。",
        "Workspace data stays on your Mac with no accounts or telemetry. Lyrics and artwork lookups use the network.",
        "ワークスペースのデータは Mac に保存され、アカウントやテレメトリーはありません。歌詞とアートワークの検索にはネットワークを使用します。"
    )

    // MARK: - Settings: About Tab

    public static let aboutTagline = LocalizedText(
        "原生 macOS 灵动岛工作空间",
        "原生 macOS 靈動島工作空間",
        "Native macOS Dynamic Island Workspace",
        "ネイティブ macOS ダイナミックアイランド"
    )
    public static let aboutDisplay = LocalizedText("当前主屏", "目前主螢幕", "Display", "ディスプレイ")
    public static let aboutCutout = LocalizedText("物理切口", "物理切口", "Cutout size", "ノッチサイズ")
    public static let aboutOpenDataFolder = LocalizedText("打开数据目录", "開啟資料夾", "Open Data Folder", "データフォルダを開く")
    public static let aboutOpenGitHub = LocalizedText("GitHub 仓库", "GitHub 儲存庫", "GitHub Repository", "GitHub リポジトリ")
    public static let aboutLicense = LocalizedText("MIT 开源协议", "MIT 開源授權", "MIT License", "MIT ライセンス")

    // MARK: - Compact Island

    public static let compactInProgress = LocalizedText("进行中", "進行中", "Live", "開催中")
    public static let compactPendingApproval = LocalizedText("待审批", "待審批", "Approve", "承認待ち")
    public static let compactConnectCalendar = LocalizedText("连接日历", "連結行事曆", "Calendar", "カレンダー")
    public static let compactWorkspace = LocalizedText("Finch", "Finch", "Finch", "Finch")
    public static let compactDropTitle = LocalizedText("松手收纳至 Finch 文件仓", "鬆手收納至 Finch 抽屜", "Drop to Add to Finch Tray", "ドロップして Finch トレイに保存")
    public static let compactDropSubtitle = LocalizedText(
        "支持 AirDrop 速传、格式转换为 PDF/JPG/PNG、以及文本片段暂存",
        "支援 AirDrop 速傳、格式轉換為 PDF/JPG/PNG、以及文字片段暫存",
        "Supports AirDrop, PDF/JPG/PNG conversion, and text snippet staging.",
        "AirDrop 共有、PDF/JPG/PNG 変換、テキスト保存に対応。"
    )

    // MARK: - Peek Island

    public static let peekReject = LocalizedText("拒绝", "拒絕", "Deny", "拒否")
    public static let peekApproveRun = LocalizedText("批准执行", "核准執行", "Approve", "承認して実行")
    public static let peekExpandLyrics = LocalizedText("展开歌词", "展開歌詞", "Lyrics", "歌詞を表示")
    public static let peekExpandConsole = LocalizedText("展开控制台", "展開控制台", "Console", "コンソール")
    public static let peekOpenTray = LocalizedText("打开文件仓", "開啟抽屜", "Open Tray", "トレイを開く")
    public static let peekJoinMeeting = LocalizedText("加入会议", "加入會議", "Join", "参加")
    public static let peekExpandCalendar = LocalizedText("展开日程", "展開日程", "Open Calendar", "カレンダーを開く")
    public static let peekExpandFinch = LocalizedText("展开 Finch 工作台", "展開 Finch 工作台", "Open Finch", "Finch を開く")
    public static let peekPause = LocalizedText("暂停", "暫停", "Pause", "一時停止")
    public static let peekResume = LocalizedText("继续", "繼續", "Resume", "再開")
    public static let peekWaitingAgent = LocalizedText("等待 Claude Code / Codex 会话接入", "等待 Claude Code / Codex 會話接入", "Waiting for Claude Code / Codex sessions", "Claude Code / Codex の接続待ち")
    public static let peekTrayTitleEmpty = LocalizedText("Finch 文件仓与剪贴板", "Finch 抽屜與剪貼簿", "Finch Tray & Clipboard", "Finch トレイとクリップボード")
    public static let peekTrayEmptySubtitle = LocalizedText(
        "拖入文件或点击展开剪贴板与格式转换",
        "拖入檔案或點擊展開剪貼簿與格式轉換",
        "Drop files or click to open clipboard & format converter",
        "ファイルをドロップ、またはクリックして開く"
    )
    public static let peekTimerRunning = LocalizedText("计时进行中", "計時進行中", "Running", "実行中")
    public static let peekTimerPaused = LocalizedText("已暂停", "已暫停", "Paused", "一時停止中")

    // MARK: - Finch Workspace

    public static let finchFocus = LocalizedText("专注", "專注", "Focus", "集中")
    public static let finchBreak = LocalizedText("休息", "休息", "Break", "休憩")
    public static let finchStartFocus = LocalizedText("开始专注", "開始專注", "Start Focus", "集中を開始")
    public static let finchPauseTimer = LocalizedText("暂停计时", "暫停計時", "Pause Timer", "一時停止")
    public static let finchSystemVolume = LocalizedText("系统音量", "系統音量", "System", "システム")
    public static let finchMediaVolume = LocalizedText("媒体音量", "媒體音量", "Media", "メディア")
    public static let finchAlertVolume = LocalizedText("提示音量", "提示音量", "Alert", "通知音")
    public static let finchMemory = LocalizedText("内存", "記憶體", "Memory", "メモリ")
    public static let finchJoinShort = LocalizedText("入会", "入會", "Join", "参加")
    public static let finchNoMeetingsToday = LocalizedText("今日暂无会议", "今日暫無會議", "No meetings today", "本日の予定なし")

    // MARK: - Lyrics Studio

    public static let lyricsEmptyTitle = LocalizedText("当前暂无正在播放的音乐", "目前暫無正在播放的音樂", "Nothing Playing", "再生中の音楽なし")
    public static let lyricsEmptySubtitle = LocalizedText(
        "在 Spotify 或 Apple Music 中播放音乐后，这里将自动同步真实封面与逐行歌词",
        "在 Spotify 或 Apple Music 中播放音樂後，這裡將自動同步真實封面與逐行歌詞",
        "Play a track in Spotify or Apple Music to sync album art and live lyrics.",
        "Spotify または Apple Music で再生すると、カバーと歌詞を自動同期します。"
    )
    public static let lyricsOpenSpotify = LocalizedText("打开 Spotify", "開啟 Spotify", "Open Spotify", "Spotify を開く")
    public static let lyricsOpenAppleMusic = LocalizedText("打开 Apple Music", "開啟 Apple Music", "Open Apple Music", "Apple Music を開く")
    public static let lyricsToggleSplitHelp = LocalizedText("切换分栏播放与歌词", "切換分欄播放與歌詞", "Switch to split player", "分割表示に切り替え")
    public static let lyricsToggleImmersiveHelp = LocalizedText("切换沉浸全屏歌词", "切換沉浸全螢幕歌詞", "Switch to immersive lyrics", "没入型歌詞に切り替え")
    public static let lyricsLoading = LocalizedText("正在获取同步歌词…", "正在取得同步歌詞…", "Loading synced lyrics…", "同期歌詞を読み込み中…")
    public static let lyricsNoSynced = LocalizedText("暂无同步歌词", "暫無同步歌詞", "No synced lyrics", "同期歌詞なし")
    public static let lyricsIdleArtist = LocalizedText("打开 Spotify 或 Apple Music", "開啟 Spotify 或 Apple Music", "Open Spotify or Apple Music", "Spotify / Apple Music を起動")

    // MARK: - Calendar Agenda

    public static let calendarNewEvent = LocalizedText("新建日程", "新增日程", "New Event", "予定を追加")
    public static let calendarBannerPrompt = LocalizedText(
        "连接 macOS 日历以同步真实日程与会议入会链接",
        "連結 macOS 行事曆以同步真實日程與會議入會連結",
        "Connect macOS Calendar to sync real events and join links.",
        "macOS カレンダーを連携して予定と会議リンクを同期します。"
    )
    public static let calendarAuthorizeBtn = LocalizedText("授权日历", "授權行事曆", "Authorize", "許可する")
    public static let calendarTitlePlaceholder = LocalizedText("输入日程标题…", "輸入日程標題…", "Event title…", "予定のタイトル…")
    public static let calendarAdd = LocalizedText("添加", "新增", "Add", "追加")
    public static let calendarEmptyDay = LocalizedText("当日暂无日程安排", "當日暫無日程安排", "No events scheduled for this day", "この日の予定はありません")
    public static let calendarUpcoming = LocalizedText("即将到来", "即將到來", "Upcoming", "今後の予定")
    public static let calendarAllDay = LocalizedText("全天日程", "全天日程", "All-day", "終日")
    public static let calendarAllDayShort = LocalizedText("全天", "全天", "All-day", "終日")
    public static let calendarSoon = LocalizedText("即将开始", "即將開始", "Starting soon", "まもなく開始")
    public static let calendarUntitled = LocalizedText("未命名日程", "未命名日程", "Untitled Event", "無題の予定")
    public static let calendarLocalLocation = LocalizedText("Finch 本地日程", "Finch 本地日程", "Finch Local Event", "Finch ローカル予定")
    public static let calendarPermissionError = LocalizedText("未授予系统日历完全访问权限", "未授予系統行事曆完整取用權限", "Full Calendar access was not granted.", "カレンダーのフルアクセスが許可されていません。")

    // MARK: - Tray & Clipboard

    public static let trayAirDropAll = LocalizedText("AirDrop 全部", "AirDrop 全部", "AirDrop All", "すべて AirDrop")
    public static let trayClearHistory = LocalizedText("清理历史", "清理歷史", "Clear", "履歴を消去")
    public static let trayNewPocketPlaceholder = LocalizedText("新口袋名称…", "新口袋名稱…", "Pocket name…", "ポケット名…")
    public static let trayCreate = LocalizedText("创建", "建立", "Create", "作成")
    public static let trayEmptyDropTitle = LocalizedText(
        "拖拽文件至顶部灵动岛，或拖拽时轻摇鼠标呼出口袋",
        "拖曳檔案至頂部靈動島，或拖曳時輕搖滑鼠呼出口袋",
        "Drop files on the island, or shake while dragging to open",
        "アイランドにドロップ、またはドラッグ中に振って開く"
    )
    public static let trayEmptyDropSubtitle = LocalizedText(
        "支持一键 AirDrop 与格式转换（PDF / PNG / JPG / MP4 / M4A）",
        "支援一鍵 AirDrop 與格式轉換（PDF / PNG / JPG / MP4 / M4A）",
        "One-click AirDrop & local conversion (PDF / PNG / JPG / MP4 / M4A).",
        "AirDrop 共有とローカル変換（PDF / PNG / JPG / MP4 / M4A）に対応。"
    )
    public static let trayPickFiles = LocalizedText("选择文件…", "選擇檔案…", "Choose Files…", "ファイルを選択…")
    public static let traySearchPlaceholder = LocalizedText("搜索剪贴板历史…", "搜尋剪貼簿歷史…", "Search clipboard history…", "クリップボードを検索…")
    public static let trayEmptyClipboard = LocalizedText(
        "暂无剪贴板记录 · 复制任意文本、链接或文件后将自动记录并持久化",
        "暫無剪貼簿記錄 · 複製任意文字、連結或檔案後將自動記錄並持久化",
        "No clipboard items yet — copied text, links, and files appear here.",
        "履歴はありません。コピーしたテキストやリンクが自動で保存されます。"
    )
    public static let trayFileFallback = LocalizedText("文件", "檔案", "File", "ファイル")
    public static let trayDefaultPocket = LocalizedText("默认口袋", "預設口袋", "Default", "デフォルト")
    public static let trayDesignPocket = LocalizedText("设计素材", "設計素材", "Design Assets", "デザイン素材")
    public static let traySharePocket = LocalizedText("待发文件", "待發檔案", "To Share", "共有予定")
    public static let clipAll = LocalizedText("全部", "全部", "All", "すべて")
    public static let clipText = LocalizedText("文本", "文字", "Text", "テキスト")
    public static let clipLink = LocalizedText("链接", "連結", "Links", "リンク")
    public static let clipCode = LocalizedText("代码", "程式碼", "Code", "コード")
    public static let clipFile = LocalizedText("文件", "檔案", "Files", "ファイル")
    public static let timeJustNow = LocalizedText("刚刚", "剛剛", "Now", "たった今")

    // MARK: - AI Agents

    public static let agentsEmptyMessage = LocalizedText(
        "当前未检测到运行中的本地 AI 工具（支持 Antigravity / Claude Code / Codex / Cursor / Ollama）",
        "目前未偵測到運行中的本地 AI 工具（支援 Antigravity / Claude Code / Codex / Cursor / Ollama）",
        "No running local AI tools detected (Antigravity, Claude Code, Codex, Cursor, Ollama).",
        "実行中のローカル AI ツールは検出されていません。"
    )
    public static let agentsQuotaHint = LocalizedText(
        "实时进程监控已开启 · 通过 finch-hook.sh usage 可接入精确配额进度",
        "即時進程監控已開啟 · 透過 finch-hook.sh usage 可接入精確配額進度",
        "Live process monitoring active · Use finch-hook.sh usage to report quotas.",
        "プロセス監視中 · finch-hook.sh usage で使用量クォータを連携できます。"
    )
    public static let agentsCopyHookBtn = LocalizedText("复制 Hook", "複製 Hook", "Copy Hook", "Hook をコピー")
    public static let agentsCopiedHookBtn = LocalizedText("已复制 Hook", "已複製 Hook", "Copied Hook", "コピー済み")
    public static let agentsStatusIdle = LocalizedText("空闲", "閒置", "Idle", "待機中")
    public static let agentsStatusThinking = LocalizedText("思考中", "思考中", "Thinking", "思考中")
    public static let agentsStatusWaiting = LocalizedText("等待中", "等待中", "Waiting", "待機中")
    public static let agentsStatusEditing = LocalizedText("编辑中", "編輯中", "Editing", "編集中")
    public static let agentsStatusRunning = LocalizedText("执行中", "執行中", "Running", "実行中")
    public static let agentsStatusDetected = LocalizedText("已打开", "已開啟", "Open", "起動中")
    public static let agentsStepDoneFallback = LocalizedText("已完成，等待下一条指令", "已完成，等待下一條指令", "Done, awaiting next instruction", "完了・次の指示を待機中")
    public static let agentsDetectedDetail = LocalizedText(
        "已打开，暂未读取到任务（可通过 Hook 上报）",
        "已開啟，暫未讀取到任務（可透過 Hook 上報）",
        "Open — no active session log found (report via Hook).",
        "起動中（セッションログ未検出・Hook で連携可）"
    )
    public static let agentsSessionInProgress = LocalizedText("会话进行中", "會話進行中", "Session active", "セッション実行中")
    public static let agentsApprovalApproved = LocalizedText("已批准 AI 操作", "已核准 AI 操作", "AI Action Approved", "AI 操作を承認しました")
    public static let agentsApprovalDenied = LocalizedText("已拒绝 AI 操作", "已拒絕 AI 操作", "AI Action Denied", "AI 操作を拒否しました")
    public static let agentsApproveShort = LocalizedText("批准", "核准", "Approve", "承認")
    public static let agentsBridgeCopiedTitle = LocalizedText("已复制本地桥接命令", "已複製本地橋接指令", "Bridge Command Copied", "コマンドをコピーしました")

    // MARK: - Prompter

    public static let prompterNewScript = LocalizedText("新建讲稿", "新增講稿", "New Script", "新規台本")
    public static let prompterImportFile = LocalizedText("导入本地文稿 (.txt/.md)…", "匯入本地文稿 (.txt/.md)…", "Import File (.txt/.md)…", "ファイルから読み込み (.txt/.md)…")
    public static let prompterImportClipboard = LocalizedText("从剪贴板导入", "從剪貼簿匯入", "Import from Clipboard", "クリップボードから読み込み")
    public static let prompterEditCurrent = LocalizedText("编辑当前文稿", "編輯目前文稿", "Edit Script", "台本を編集")
    public static let prompterFinishEdit = LocalizedText("完成编辑", "完成編輯", "Done Editing", "編集を完了")
    public static let prompterDeleteScript = LocalizedText("删除当前讲稿", "刪除目前講稿", "Delete Script", "台本を削除")
    public static let prompterEdit = LocalizedText("编辑", "編輯", "Edit", "編集")
    public static let prompterDone = LocalizedText("完成", "完成", "Done", "完了")
    public static let prompterScrollMode = LocalizedText("滚动", "捲動", "Scroll", "スクロール")
    public static let prompterVoiceMode = LocalizedText("语音", "語音", "Voice", "音声")
    public static let prompterLockHelpLocked = LocalizedText("已锁定展开（演讲中不自动收起）", "已鎖定展開（演講中不自動收合）", "Locked open while presenting", "発表中は固定されています")
    public static let prompterLockHelpUnlocked = LocalizedText("锁定展开状态", "鎖定展開狀態", "Lock expanded state", "展開状態を固定")
    public static let prompterEmptyTitle = LocalizedText("还没有提词文稿", "還沒有提詞文稿", "No Script Yet", "台本がまだありません")
    public static let prompterEmptySubtitle = LocalizedText(
        "输入你的真实演讲稿、导入本地 .txt/.md 或直接从剪贴板粘贴",
        "輸入你的真實演講稿、匯入本地 .txt/.md 或直接從剪貼簿貼上",
        "Type a script, import a .txt/.md file, or paste from your clipboard.",
        "台本を入力、.txt/.md を読み込み、またはクリップボードから貼り付け。"
    )
    public static let prompterStartWriting = LocalizedText("开始编写", "開始編寫", "Start Writing", "書き始める")
    public static let prompterCountdownHint = LocalizedText("轻点「开始」进入 3 秒准备倒计时", "輕點「開始」進入 3 秒準備倒數", "Click Start for a 3-second countdown", "「開始」で 3 秒カウントダウンが始まります")
    public static let prompterStart = LocalizedText("开始", "開始", "Start", "開始")
    public static let prompterListening = LocalizedText("聆听中", "聆聽中", "Listening", "音声追従中")
    public static let prompterDefaultScriptTitle = LocalizedText("我的讲稿", "我的講稿", "My Script", "マイ台本")
    public static let prompterClipboardScriptTitle = LocalizedText("剪贴板讲稿", "剪貼簿講稿", "Clipboard Script", "クリップボード台本")
    public static let prompterOpenPanelTitle = LocalizedText("导入本地提词文稿", "匯入本地提詞文稿", "Import Prompter Script", "プロンプター台本を読み込む")
    public static let prompterVoiceOff = LocalizedText("未开启", "未開啟", "Off", "オフ")
    public static let prompterVoiceNoMicPerm = LocalizedText("模拟跟随（无麦克风权限）", "模擬跟隨（無麥克風權限）", "No mic permission", "マイク権限なし")
    public static let prompterVoiceRequesting = LocalizedText("请求麦克风权限中", "請求麥克風權限中", "Requesting mic access", "マイク権限を確認中")
    public static let prompterVoiceNoMic = LocalizedText("未检测到麦克风", "未偵測到麥克風", "No microphone found", "マイクが見つかりません")
    public static let prompterVoiceActive = LocalizedText("正在跟随人声", "正在跟隨人聲", "Following voice", "音声に追従中")
    public static let prompterVoiceError = LocalizedText("音频启动失败", "音訊啟動失敗", "Audio engine failed", "オーディオ起動失敗")

    // MARK: - Widgets Bento

    public static let widgetsSyncReminders = LocalizedText("同步提醒", "同步提醒", "Sync", "同期")
    public static let widgetsSyncing = LocalizedText("同步中…", "同步中…", "Syncing…", "同期中…")
    public static let widgetsAddTodoPlaceholder = LocalizedText("添加新待办…", "新增待辦…", "Add to-do…", "ToDo を追加…")
    public static let widgetsEmptyTodos = LocalizedText(
        "暂无待办事项 · 回车添加或同步系统提醒",
        "暫無待辦事項 · Enter 新增或同步系統提醒",
        "No to-dos yet — press Return or sync Reminders.",
        "ToDo はありません。Return で追加または同期。"
    )
    public static let widgetsNotesPlaceholder = LocalizedText(
        "在此输入真实备忘、灵感或会议速记（自动本地保存）…",
        "在此輸入真實備忘、靈感或會議速記（自動本地儲存）…",
        "Jot down notes, ideas, or meeting highlights (saved locally)…",
        "メモや会議の要点を入力（ローカルに自動保存）…"
    )
    public static let widgetsFocus25 = LocalizedText("专注 25m", "專注 25m", "Focus 25m", "集中 25分")
    public static let widgetsAirDropTray = LocalizedText("AirDrop 文件仓", "AirDrop 抽屜", "AirDrop Tray", "AirDrop トレイ")
    public static let widgetsClearClipboard = LocalizedText("清理剪贴板", "清理剪貼簿", "Clear Clipboard", "クリップボード消去")

    // MARK: - Mirror

    public static let mirrorOff = LocalizedText("关闭", "關閉", "Off", "オフ")
    public static let mirrorNatural = LocalizedText("自然白", "自然白", "Natural", "自然光")
    public static let mirrorWarm = LocalizedText("暖光", "暖光", "Warm", "暖色")
    public static let mirrorCool = LocalizedText("冷光", "冷光", "Cool", "寒色")
    public static let mirrorReconnect = LocalizedText("重新连接镜头", "重新連線鏡頭", "Reconnect Camera", "カメラに再接続")
    public static let mirrorOpenPermissions = LocalizedText("打开系统摄像头权限", "開啟系統攝影機權限", "Camera Settings", "カメラ設定を開く")
    public static let mirrorPrivacyBadge = LocalizedText(
        "已启用水平镜像 · 离开本页自动关闭镜头",
        "已啟用水平鏡像 · 離開本頁自動關閉鏡頭",
        "Horizontally mirrored · Stops automatically on exit",
        "左右反転表示 · ページを離れると自動停止"
    )
    public static let mirrorRingLight = LocalizedText("PROLED 补光环", "PROLED 補光環", "PROLED Ring Light", "PROLED リングライト")
    public static let mirrorStatusIdle = LocalizedText("未启用", "未啟用", "Idle", "待機中")
    public static let mirrorStatusConnecting = LocalizedText("正在连接前置镜头…", "正在連線前鏡頭…", "Connecting to camera…", "カメラに接続中…")
    public static let mirrorStatusRequesting = LocalizedText("正在请求摄像头权限…", "正在請求攝影機權限…", "Requesting camera access…", "カメラ権限を確認中…")
    public static let mirrorStatusDenied = LocalizedText("摄像头权限未开启", "攝影機權限未開啟", "Camera access is disabled", "カメラ権限がオフです")
    public static let mirrorStatusRequestDenied = LocalizedText("请在系统设置中允许访问摄像头", "請在系統設定中允許取用攝影機", "Allow camera access in System Settings", "システム設定でカメラを許可してください")
    public static let mirrorStatusUnavailable = LocalizedText("摄像头不可用", "攝影機不可用", "Camera unavailable", "カメラを使用できません")
    public static let mirrorStatusClosedPrivacy = LocalizedText("已关闭摄像头（保护隐私）", "已關閉攝影機（保護隱私）", "Camera stopped for privacy", "プライバシー保護のため停止中")
    public static let mirrorStatusReconnecting = LocalizedText("正在重新连接镜头…", "正在重新連線鏡頭…", "Reconnecting camera…", "カメラに再接続中…")
    public static let mirrorStatusRunning = LocalizedText("实时镜像已开启", "即時鏡像已開啟", "Live mirror active", "ライブミラー稼働中")
    public static let mirrorStatusNoFront = LocalizedText("未检测到可用前置摄像头", "未偵測到可用前鏡頭", "No front camera detected", "カメラが検出されませんでした")
    public static let mirrorStatusFailedStart = LocalizedText("摄像头未能启动，请点击重试或检查系统权限", "攝影機未能啟動，請點擊重試或檢查系統權限", "Camera failed to start — retry or check permissions", "カメラを起動できませんでした")

    // MARK: - Toasts & Errors

    public static let toastAirDropEmptyTitle = LocalizedText("当前口袋暂无文件", "目前口袋暫無檔案", "Pocket is Empty", "ポケットは空です")
    public static let toastAirDropEmptySub = LocalizedText("先拖入文件后再使用 AirDrop", "先拖入檔案後再使用 AirDrop", "Drop files first to share via AirDrop", "先にファイルを追加してください")
    public static let toastAirDropOpening = LocalizedText("正在打开隔空投送", "正在開啟 AirDrop", "Opening AirDrop", "AirDrop を開いています")
    public static let toastAirDropUnavailable = LocalizedText("AirDrop 当前不可用", "AirDrop 目前不可用", "AirDrop Unavailable", "AirDrop は利用できません")
    public static let toastAirDropCopiedFallback = LocalizedText("已复制文件引用到剪贴板", "已複製檔案參照到剪貼簿", "File references copied to clipboard", "ファイル参照をコピーしました")
    public static let toastClipboardCopied = LocalizedText("已复制到剪贴板", "已複製到剪貼簿", "Copied to Clipboard", "クリップボードにコピーしました")
    public static let toastClipboardCleared = LocalizedText("已清理剪贴板历史", "已清理剪貼簿歷史", "Clipboard History Cleared", "履歴を消去しました")
    public static let toastClipboardKeptPinned = LocalizedText("已保留置顶条目", "已保留釘選項目", "Pinned items kept", "ピン留め項目は保持しました")
    public static let toastSnippetSaved = LocalizedText("已保存文本片段", "已儲存文字片段", "Text Snippet Saved", "テキストを保存しました")
    public static let toastConvertFailed = LocalizedText("转换失败", "轉換失敗", "Conversion Failed", "変換に失敗しました")
    public static let toastRemindersDenied = LocalizedText("未获得提醒事项权限", "未獲得提醒事項權限", "Reminders Access Denied", "リマインダー権限がありません")
    public static let toastRemindersDeniedSub = LocalizedText("可在系统设置 → 隐私与安全性中开启", "可在系統設定 → 隱私權與安全性中開啟", "Enable in System Settings → Privacy & Security", "システム設定 → プライバシーとセキュリティで許可")
    public static let toastRemindersUpToDate = LocalizedText("系统提醒已是最新", "系統提醒已是最新", "Reminders Up to Date", "リマインダーは最新です")
    public static let toastRemindersSource = LocalizedText("来源：macOS 提醒事项", "來源：macOS 提醒事項", "Source: macOS Reminders", "出典：macOS リマインダー")
    public static let toastRemindersFailed = LocalizedText("同步提醒失败", "同步提醒失敗", "Sync Failed", "同期に失敗しました")
    public static let toastRunningShortcut = LocalizedText("正在运行快捷指令", "正在執行捷徑", "Running Shortcut", "ショートカットを実行中")
    public static let toastPomodoroPinned = LocalizedText("倒计时已钉在灵动岛右侧", "倒數已釘在靈動島右側", "Countdown pinned to the island wing", "カウントダウンをアイランドに表示中")
    public static let toastPomodoroDoneSub = LocalizedText("轻触灵动岛休息一下", "輕點靈動島休息一下", "Tap the island to take a short break", "アイランドをタップして休憩しましょう")

    public static let errImageLoad = LocalizedText("无法读取源图像文件", "無法讀取來源圖像檔案", "Unable to read source image", "元画像を読み込めません")
    public static let errImageEncoder = LocalizedText("无法创建目标图像编码器", "無法建立目標圖像編碼器", "Unable to create image encoder", "画像エンコーダーを作成できません")
    public static let errImageEncode = LocalizedText("编码写入失败", "編碼寫入失敗", "Failed to write encoded image", "画像の書き込みに失敗しました")
    public static let errPDFSave = LocalizedText("PDF 保存失败", "PDF 儲存失敗", "Failed to save PDF", "PDF の保存に失敗しました")
    public static let errPDFContext = LocalizedText("无法创建 PDF 上下文", "無法建立 PDF 上下文", "Unable to create PDF context", "PDF コンテキストを作成できません")
    public static let errExportSession = LocalizedText("无法初始化导出会话", "無法初始化匯出工作階段", "Unable to initialize export session", "書き出しセッションを初期化できません")

    // MARK: - Parameterized Formatters

    public static func minutesMeeting(_ minutes: Int, lang: ResolvedLanguage) -> String {
        switch lang {
        case .zhHans: return "\(minutes)m 会议"
        case .zhHant: return "\(minutes)m 會議"
        case .en: return "\(minutes)m mtg"
        case .ja: return "\(minutes)分 会議"
        }
    }

    public static func minutesJoin(_ minutes: Int, lang: ResolvedLanguage) -> String {
        switch lang {
        case .zhHans: return "\(minutes)m 入会"
        case .zhHant: return "\(minutes)m 入會"
        case .en: return "\(minutes)m join"
        case .ja: return "\(minutes)分 参加"
        }
    }

    public static func filesCount(_ count: Int, lang: ResolvedLanguage) -> String {
        switch lang {
        case .zhHans: return "\(count) 文件"
        case .zhHant: return "\(count) 檔案"
        case .en: return count == 1 ? "1 file" : "\(count) files"
        case .ja: return "\(count) 件"
        }
    }

    public static func trayStagedCount(_ count: Int, lang: ResolvedLanguage) -> String {
        switch lang {
        case .zhHans: return "文件仓 · \(count) 个暂存项"
        case .zhHant: return "抽屜 · \(count) 個暫存項"
        case .en: return count == 1 ? "Tray · 1 staged item" : "Tray · \(count) staged items"
        case .ja: return "トレイ・\(count) 件"
        }
    }

    public static func trayLatestItem(_ name: String, lang: ResolvedLanguage) -> String {
        switch lang {
        case .zhHans: return "最新暂存：\(name)"
        case .zhHant: return "最新暫存：\(name)"
        case .en: return "Latest: \(name)"
        case .ja: return "最新：\(name)"
        }
    }

    public static func agentRequestTool(_ agent: String, tool: String, lang: ResolvedLanguage) -> String {
        switch lang {
        case .zhHans: return "\(agent) · 请求 \(tool)"
        case .zhHant: return "\(agent) · 請求 \(tool)"
        case .en: return "\(agent) · Requests \(tool)"
        case .ja: return "\(agent) · \(tool) の承認待ち"
        }
    }

    public static func convertTo(_ format: String, lang: ResolvedLanguage) -> String {
        switch lang {
        case .zhHans: return "转 \(format)"
        case .zhHant: return "轉 \(format)"
        case .en: return "→ \(format)"
        case .ja: return "\(format) へ"
        }
    }

    public static func weeklyPercent(_ percent: Int, resetLabel: String, lang: ResolvedLanguage) -> String {
        switch lang {
        case .zhHans: return "周 \(percent)% · \(resetLabel)"
        case .zhHant: return "週 \(percent)% · \(resetLabel)"
        case .en: return "Wk \(percent)% · \(resetLabel)"
        case .ja: return "週 \(percent)% · \(resetLabel)"
        }
    }

    public static func joinWithPlatform(_ platform: String, lang: ResolvedLanguage) -> String {
        switch lang {
        case .zhHans: return "入会 · \(platform)"
        case .zhHant: return "入會 · \(platform)"
        case .en: return "Join · \(platform)"
        case .ja: return "参加・\(platform)"
        }
    }

    public static func localBridgePort(_ port: UInt16, lang: ResolvedLanguage) -> String {
        switch lang {
        case .zhHans: return "本地桥接 127.0.0.1:\(port)"
        case .zhHant: return "本地橋接 127.0.0.1:\(port)"
        case .en: return "Local Bridge 127.0.0.1:\(port)"
        case .ja: return "ローカル連携 127.0.0.1:\(port)"
        }
    }

    public static func advancedModeToggle(_ isOn: Bool, lang: ResolvedLanguage) -> String {
        switch lang {
        case .zhHans: return isOn ? "高级模式：开" : "高级模式：关"
        case .zhHant: return isOn ? "進階模式：開" : "進階模式：關"
        case .en: return isOn ? "Advanced: On" : "Advanced: Off"
        case .ja: return isOn ? "詳細：オン" : "詳細：オフ"
        }
    }

    public static func sessionLabel(_ session: String, lang: ResolvedLanguage) -> String {
        switch lang {
        case .zhHans: return "会话：\(session)"
        case .zhHant: return "會話：\(session)"
        case .en: return "Session: \(session)"
        case .ja: return "セッション：\(session)"
        }
    }

    public static func audioAppVolume(_ appName: String, lang: ResolvedLanguage) -> String {
        switch lang {
        case .zhHans, .zhHant: return "\(appName) 音量"
        case .en: return "\(appName)"
        case .ja: return "\(appName) 音量"
        }
    }

    public static func scriptNumber(_ n: Int, lang: ResolvedLanguage) -> String {
        switch lang {
        case .zhHans: return "讲稿 \(n)"
        case .zhHant: return "講稿 \(n)"
        case .en: return "Script \(n)"
        case .ja: return "台本 \(n)"
        }
    }

    public static func minutesAgo(_ mins: Int, lang: ResolvedLanguage) -> String {
        switch lang {
        case .zhHans: return "\(mins)m 前"
        case .zhHant: return "\(mins)m 前"
        case .en: return "\(mins)m ago"
        case .ja: return "\(mins)分前"
        }
    }

    public static func hoursAgo(_ hours: Int, lang: ResolvedLanguage) -> String {
        switch lang {
        case .zhHans: return "\(hours)h 前"
        case .zhHant: return "\(hours)h 前"
        case .en: return "\(hours)h ago"
        case .ja: return "\(hours)時間前"
        }
    }

    public static func minutesLater(_ mins: Int, lang: ResolvedLanguage) -> String {
        switch lang {
        case .zhHans: return "\(mins) 分钟后"
        case .zhHant: return "\(mins) 分鐘後"
        case .en: return "in \(mins) min"
        case .ja: return "\(mins) 分後"
        }
    }

    public static func hoursLater(_ hours: Int, minutes: Int, lang: ResolvedLanguage) -> String {
        switch lang {
        case .zhHans: return minutes == 0 ? "\(hours) 小时后" : "\(hours)小时\(minutes)分后"
        case .zhHant: return minutes == 0 ? "\(hours) 小時後" : "\(hours)小時\(minutes)分後"
        case .en: return minutes == 0 ? "in \(hours)h" : "in \(hours)h \(minutes)m"
        case .ja: return minutes == 0 ? "\(hours)時間後" : "\(hours)時間\(minutes)分後"
        }
    }

    public static func addedFilesCount(_ count: Int, lang: ResolvedLanguage) -> String {
        switch lang {
        case .zhHans: return "已收纳 \(count) 个文件"
        case .zhHant: return "已收納 \(count) 個檔案"
        case .en: return count == 1 ? "Added 1 file" : "Added \(count) files"
        case .ja: return "\(count) 件のファイルを追加"
        }
    }

    public static func airDropCount(_ count: Int, lang: ResolvedLanguage) -> String {
        switch lang {
        case .zhHans: return "共 \(count) 个文件"
        case .zhHant: return "共 \(count) 個檔案"
        case .en: return count == 1 ? "1 file" : "\(count) files"
        case .ja: return "合計 \(count) 件"
        }
    }

    public static func convertedToFormat(_ format: String, lang: ResolvedLanguage) -> String {
        switch lang {
        case .zhHans: return "已转换为 \(format)"
        case .zhHant: return "已轉換為 \(format)"
        case .en: return "Converted to \(format)"
        case .ja: return "\(format) に変換しました"
        }
    }

    public static func syncedRemindersCount(_ count: Int, lang: ResolvedLanguage) -> String {
        switch lang {
        case .zhHans: return "已同步 \(count) 条系统提醒"
        case .zhHant: return "已同步 \(count) 條系統提醒"
        case .en: return count == 1 ? "Synced 1 reminder" : "Synced \(count) reminders"
        case .ja: return "\(count) 件のリマインダーを同期"
        }
    }

    public static func startedPomodoroTitle(_ modeLabel: String, minutes: Int, lang: ResolvedLanguage) -> String {
        switch lang {
        case .zhHans: return "已开启「\(modeLabel)」· \(minutes) 分钟"
        case .zhHant: return "已開啟「\(modeLabel)」· \(minutes) 分鐘"
        case .en: return "\(modeLabel) · \(minutes) min started"
        case .ja: return "「\(modeLabel)」\(minutes) 分を開始"
        }
    }

    public static func finishedPomodoroTitle(_ modeLabel: String, lang: ResolvedLanguage) -> String {
        switch lang {
        case .zhHans: return "「\(modeLabel)」时间到！"
        case .zhHant: return "「\(modeLabel)」時間到！"
        case .en: return "\(modeLabel) Complete!"
        case .ja: return "「\(modeLabel)」終了！"
        }
    }

    public static func processInfo(pid: String, cpu: Double, etime: String, lang: ResolvedLanguage) -> String {
        let cpuStr = String(format: "%.1f", cpu)
        switch lang {
        case .zhHans: return "PID \(pid) · CPU \(cpuStr)% · 运行 \(etime)"
        case .zhHant: return "PID \(pid) · CPU \(cpuStr)% · 執行 \(etime)"
        case .en: return "PID \(pid) · CPU \(cpuStr)% · Up \(etime)"
        case .ja: return "PID \(pid) · CPU \(cpuStr)% · 稼働 \(etime)"
        }
    }

    public static func cutoutDimensions(width: CGFloat, height: CGFloat, midX: CGFloat, lang: ResolvedLanguage) -> String {
        let w = String(format: "%.0f", width)
        let h = String(format: "%.0f", height)
        let x = String(format: "%.1f", midX)
        switch lang {
        case .zhHans: return "\(w) × \(h) pt（居中 x=\(x)）"
        case .zhHant: return "\(w) × \(h) pt（置中 x=\(x)）"
        case .en: return "\(w) × \(h) pt (center x=\(x))"
        case .ja: return "\(w) × \(h) pt（中央 x=\(x)）"
        }
    }

    public static func clipboardEntryCount(_ count: Int, lang: ResolvedLanguage) -> String {
        switch lang {
        case .zhHans: return "已记录 \(count) 条"
        case .zhHant: return "已記錄 \(count) 條"
        case .en: return count == 1 ? "1 item stored" : "\(count) items stored"
        case .ja: return "\(count) 件保存済み"
        }
    }

    public static func pocketItemCount(_ count: Int, lang: ResolvedLanguage) -> String {
        switch lang {
        case .zhHans: return "\(count) 个口袋"
        case .zhHant: return "\(count) 個口袋"
        case .en: return count == 1 ? "1 pocket" : "\(count) pockets"
        case .ja: return "\(count) ポケット"
        }
    }

    public static func mirrorCameraError(_ detail: String, lang: ResolvedLanguage) -> String {
        switch lang {
        case .zhHans: return "无法打开摄像头：\(detail)"
        case .zhHant: return "無法開啟攝影機：\(detail)"
        case .en: return "Unable to open camera: \(detail)"
        case .ja: return "カメラを開けません：\(detail)"
        }
    }

    public static func mirrorRuntimeError(_ detail: String, lang: ResolvedLanguage) -> String {
        switch lang {
        case .zhHans: return "摄像头启动异常：\(detail)"
        case .zhHant: return "攝影機啟動異常：\(detail)"
        case .en: return "Camera runtime error: \(detail)"
        case .ja: return "カメラ実行エラー：\(detail)"
        }
    }

    public static func versionLabel(_ version: String, build: String, lang: ResolvedLanguage) -> String {
        switch lang {
        case .zhHans: return "版本 \(version) (\(build))"
        case .zhHant: return "版本 \(version) (\(build))"
        case .en: return "Version \(version) (\(build))"
        case .ja: return "バージョン \(version) (\(build))"
        }
    }

    // MARK: - Complete Registry for Automated Tests

    public static let allEntries: [(String, LocalizedText)] = [
        ("languageSystemDefault", languageSystemDefault),
        ("appName", appName),
        ("dynamicIslandName", dynamicIslandName),
        ("languageLabel", languageLabel),
        ("menuToggleIsland", menuToggleIsland),
        ("menuExpandFinch", menuExpandFinch),
        ("menuCollapseFinch", menuCollapseFinch),
        ("menuMaterialTheme", menuMaterialTheme),
        ("menuVisualMaterial", menuVisualMaterial),
        ("menuCompactStyle", menuCompactStyle),
        ("menuDemoActivities", menuDemoActivities),
        ("menuDemoActivitiesShort", menuDemoActivitiesShort),
        ("menuDemoApproval", menuDemoApproval),
        ("menuDemoMeeting", menuDemoMeeting),
        ("menuDemoFile", menuDemoFile),
        ("menuLockOpen", menuLockOpen),
        ("menuHoverPreview", menuHoverPreview),
        ("menuSettings", menuSettings),
        ("menuQuit", menuQuit),
        ("tabFinch", tabFinch),
        ("tabLyrics", tabLyrics),
        ("tabCalendar", tabCalendar),
        ("tabTray", tabTray),
        ("tabPrompter", tabPrompter),
        ("tabWidgets", tabWidgets),
        ("tabAgents", tabAgents),
        ("tabMirror", tabMirror),
        ("actionCollapse", actionCollapse),
        ("themeLiquidGlass", themeLiquidGlass),
        ("themeClearGlass", themeClearGlass),
        ("themeProledBlack", themeProledBlack),
        ("themeLiquidGlassDesc", themeLiquidGlassDesc),
        ("themeClearGlassDesc", themeClearGlassDesc),
        ("themeProledBlackDesc", themeProledBlackDesc),
        ("compactCompanionPill", compactCompanionPill),
        ("compactMergedWings", compactMergedWings),
        ("compactStealth", compactStealth),
        ("compactCompanionDesc", compactCompanionDesc),
        ("compactMergedDesc", compactMergedDesc),
        ("compactStealthDesc", compactStealthDesc),
        ("fullscreenNotched", fullscreenNotched),
        ("fullscreenAll", fullscreenAll),
        ("fullscreenNever", fullscreenNever),
        ("mediaSourceSystem", mediaSourceSystem),
        ("mediaSourceSpotify", mediaSourceSpotify),
        ("mediaSourceAppleMusic", mediaSourceAppleMusic),
        ("widgetCalendar", widgetCalendar),
        ("widgetPomodoro", widgetPomodoro),
        ("widgetTodos", widgetTodos),
        ("widgetNotes", widgetNotes),
        ("widgetShortcuts", widgetShortcuts),
        ("settingsTabGeneralShort", settingsTabGeneralShort),
        ("settingsTabLiquidShort", settingsTabLiquidShort),
        ("settingsTabGesturesShort", settingsTabGesturesShort),
        ("settingsTabLiveShort", settingsTabLiveShort),
        ("settingsTabFinchShort", settingsTabFinchShort),
        ("settingsTabTrayShort", settingsTabTrayShort),
        ("settingsTabDropZoneShort", settingsTabDropZoneShort),
        ("settingsTabAgentsShort", settingsTabAgentsShort),
        ("settingsTabPermissionsShort", settingsTabPermissionsShort),
        ("settingsTabAboutShort", settingsTabAboutShort),
        ("settingsTabGeneralTitle", settingsTabGeneralTitle),
        ("settingsTabLiquidTitle", settingsTabLiquidTitle),
        ("settingsTabGesturesTitle", settingsTabGesturesTitle),
        ("settingsTabLiveTitle", settingsTabLiveTitle),
        ("settingsTabFinchTitle", settingsTabFinchTitle),
        ("settingsTabTrayTitle", settingsTabTrayTitle),
        ("settingsTabDropZoneTitle", settingsTabDropZoneTitle),
        ("settingsTabAgentsTitle", settingsTabAgentsTitle),
        ("settingsTabPermissionsTitle", settingsTabPermissionsTitle),
        ("settingsTabAboutTitle", settingsTabAboutTitle),
        ("settingsLaunchAtLogin", settingsLaunchAtLogin),
        ("settingsShowMenuBarIcon", settingsShowMenuBarIcon),
        ("settingsShowInFullscreen", settingsShowInFullscreen),
        ("settingsMediaSource", settingsMediaSource),
        ("settingsSectionNotch", settingsSectionNotch),
        ("settingsPreferRoundButtons", settingsPreferRoundButtons),
        ("settingsPreferRoundButtonsCaption", settingsPreferRoundButtonsCaption),
        ("settingsAlwaysOpenOnHover", settingsAlwaysOpenOnHover),
        ("settingsAlwaysOpenOnHoverCaption", settingsAlwaysOpenOnHoverCaption),
        ("settingsDisableHaptics", settingsDisableHaptics),
        ("settingsSectionTyping", settingsSectionTyping),
        ("settingsPreventCloseTyping", settingsPreventCloseTyping),
        ("settingsLockWhileTyping", settingsLockWhileTyping),
        ("settingsWidgetMargin", settingsWidgetMargin),
        ("settingsNotchFineTune", settingsNotchFineTune),
        ("settingsNotchFineTuneCaption", settingsNotchFineTuneCaption),
        ("settingsWidth", settingsWidth),
        ("settingsHeight", settingsHeight),
        ("settingsVirtualIslandLabel", settingsVirtualIslandLabel),
        ("settingsEnable", settingsEnable),
        ("settingsTransparentVirtual", settingsTransparentVirtual),
        ("settingsTransparentVirtualCaption", settingsTransparentVirtualCaption),
        ("settingsSectionOther", settingsSectionOther),
        ("settingsShowcaseMode", settingsShowcaseMode),
        ("settingsShowcaseModeCaption", settingsShowcaseModeCaption),
        ("settingsResetAll", settingsResetAll),
        ("settingsResetDoneTitle", settingsResetDoneTitle),
        ("settingsResetDoneSubtitle", settingsResetDoneSubtitle),
        ("settingsResetConfirmTitle", settingsResetConfirmTitle),
        ("settingsResetConfirmMessage", settingsResetConfirmMessage),
        ("actionCancel", actionCancel),
        ("actionReset", actionReset),
        ("settingsPreview", settingsPreview),
        ("settingsThemeLabel", settingsThemeLabel),
        ("settingsCompactStyleLabel", settingsCompactStyleLabel),
        ("settingsFloatingDock", settingsFloatingDock),
        ("settingsShowMirrorInDock", settingsShowMirrorInDock),
        ("settingsShowSettingsInDock", settingsShowSettingsInDock),
        ("settingsDockMagnification", settingsDockMagnification),
        ("settingsDockSize", settingsDockSize),
        ("settingsDockAutoHide", settingsDockAutoHide),
        ("settingsDockItemsOrder", settingsDockItemsOrder),
        ("dockSettingsTooltip", dockSettingsTooltip),
        ("dockOpenItem", dockOpenItem),
        ("dockRemoveFromDock", dockRemoveFromDock),
        ("dockHideMirror", dockHideMirror),
        ("dockHideSettings", dockHideSettings),
        ("dockCustomizeMenu", dockCustomizeMenu),
        ("dockFinishCustomize", dockFinishCustomize),
        ("dockResetDefault", dockResetDefault),
        ("dockPreferencesMenu", dockPreferencesMenu),
        ("dockCustomizeTitle", dockCustomizeTitle),
        ("dockCustomizeHint", dockCustomizeHint),
        ("settingsDynamicWingShrink", settingsDynamicWingShrink),
        ("settingsDynamicWingShrinkCaption", settingsDynamicWingShrinkCaption),
        ("settingsSampleTrack", settingsSampleTrack),
        ("settingsHoverDelay", settingsHoverDelay),
        ("settingsHoverOpensWorkspace", settingsHoverOpensWorkspace),
        ("settingsHoverOpensWorkspaceCaption", settingsHoverOpensWorkspaceCaption),
        ("settingsSwipeGestures", settingsSwipeGestures),
        ("settingsPullDownExpand", settingsPullDownExpand),
        ("settingsSwipeUpCollapse", settingsSwipeUpCollapse),
        ("settingsHorizontalSwipeTabs", settingsHorizontalSwipeTabs),
        ("settingsHapticsFeedback", settingsHapticsFeedback),
        ("settingsEnableHaptics", settingsEnableHaptics),
        ("settingsHardwareStatus", settingsHardwareStatus),
        ("settingsDirectTouchReady", settingsDirectTouchReady),
        ("settingsPointerMode", settingsPointerMode),
        ("settingsLyricsLayout", settingsLyricsLayout),
        ("settingsLyricsImmersive", settingsLyricsImmersive),
        ("settingsLyricsSplit", settingsLyricsSplit),
        ("settingsMeetingLeadTime", settingsMeetingLeadTime),
        ("settingsMeetingLeadCaption", settingsMeetingLeadCaption),
        ("settingsQuickTest", settingsQuickTest),
        ("settingsTestApproval", settingsTestApproval),
        ("settingsTestMeeting", settingsTestMeeting),
        ("settingsTestFile", settingsTestFile),
        ("settingsEnabledWidgets", settingsEnabledWidgets),
        ("settingsPrompter", settingsPrompter),
        ("settingsPrompterCountdown", settingsPrompterCountdown),
        ("settingsPrompterFontSize", settingsPrompterFontSize),
        ("settingsMirrorRingLight", settingsMirrorRingLight),
        ("settingsTrayDefaultView", settingsTrayDefaultView),
        ("settingsFilePockets", settingsFilePockets),
        ("settingsClipboardHistory", settingsClipboardHistory),
        ("settingsActivePockets", settingsActivePockets),
        ("settingsClearCurrentPocket", settingsClearCurrentPocket),
        ("settingsClipboardMonitor", settingsClipboardMonitor),
        ("settingsEnableClipboardMonitor", settingsEnableClipboardMonitor),
        ("settingsClearUnpinnedHistory", settingsClearUnpinnedHistory),
        ("settingsDragBehavior", settingsDragBehavior),
        ("settingsDragToTop", settingsDragToTop),
        ("settingsShakeToOpen", settingsShakeToOpen),
        ("settingsShakeCaption", settingsShakeCaption),
        ("settingsSupportedFormats", settingsSupportedFormats),
        ("settingsFormatsImages", settingsFormatsImages),
        ("settingsFormatsText", settingsFormatsText),
        ("settingsFormatsVideo", settingsFormatsVideo),
        ("settingsBridgeStatus", settingsBridgeStatus),
        ("settingsBridgeRunning", settingsBridgeRunning),
        ("settingsBridgeStopped", settingsBridgeStopped),
        ("settingsAdvancedTelemetry", settingsAdvancedTelemetry),
        ("settingsAdvancedTelemetryToggle", settingsAdvancedTelemetryToggle),
        ("settingsDetectedTools", settingsDetectedTools),
        ("settingsNoDetectedTools", settingsNoDetectedTools),
        ("settingsRefreshNow", settingsRefreshNow),
        ("settingsHookSnippet", settingsHookSnippet),
        ("settingsCopyHook", settingsCopyHook),
        ("settingsCopiedHook", settingsCopiedHook),
        ("permCalendar", permCalendar),
        ("permCalendarDesc", permCalendarDesc),
        ("permReminders", permReminders),
        ("permRemindersDesc", permRemindersDesc),
        ("permCamera", permCamera),
        ("permCameraDesc", permCameraDesc),
        ("permMicrophone", permMicrophone),
        ("permMicrophoneDesc", permMicrophoneDesc),
        ("permAutomation", permAutomation),
        ("permAutomationDesc", permAutomationDesc),
        ("permAuthorized", permAuthorized),
        ("permDenied", permDenied),
        ("permNotDetermined", permNotDetermined),
        ("permOnDemand", permOnDemand),
        ("permAuthorize", permAuthorize),
        ("permOpenSettings", permOpenSettings),
        ("permPrivacyBanner", permPrivacyBanner),
        ("aboutTagline", aboutTagline),
        ("aboutDisplay", aboutDisplay),
        ("aboutCutout", aboutCutout),
        ("aboutOpenDataFolder", aboutOpenDataFolder),
        ("aboutOpenGitHub", aboutOpenGitHub),
        ("aboutLicense", aboutLicense),
        ("compactInProgress", compactInProgress),
        ("compactPendingApproval", compactPendingApproval),
        ("compactConnectCalendar", compactConnectCalendar),
        ("compactWorkspace", compactWorkspace),
        ("compactDropTitle", compactDropTitle),
        ("compactDropSubtitle", compactDropSubtitle),
        ("peekReject", peekReject),
        ("peekApproveRun", peekApproveRun),
        ("peekExpandLyrics", peekExpandLyrics),
        ("peekExpandConsole", peekExpandConsole),
        ("peekOpenTray", peekOpenTray),
        ("peekJoinMeeting", peekJoinMeeting),
        ("peekExpandCalendar", peekExpandCalendar),
        ("peekExpandFinch", peekExpandFinch),
        ("peekPause", peekPause),
        ("peekResume", peekResume),
        ("peekWaitingAgent", peekWaitingAgent),
        ("peekTrayTitleEmpty", peekTrayTitleEmpty),
        ("peekTrayEmptySubtitle", peekTrayEmptySubtitle),
        ("peekTimerRunning", peekTimerRunning),
        ("peekTimerPaused", peekTimerPaused),
        ("finchFocus", finchFocus),
        ("finchBreak", finchBreak),
        ("finchStartFocus", finchStartFocus),
        ("finchPauseTimer", finchPauseTimer),
        ("finchSystemVolume", finchSystemVolume),
        ("finchMediaVolume", finchMediaVolume),
        ("finchAlertVolume", finchAlertVolume),
        ("finchMemory", finchMemory),
        ("finchJoinShort", finchJoinShort),
        ("finchNoMeetingsToday", finchNoMeetingsToday),
        ("lyricsEmptyTitle", lyricsEmptyTitle),
        ("lyricsEmptySubtitle", lyricsEmptySubtitle),
        ("lyricsOpenSpotify", lyricsOpenSpotify),
        ("lyricsOpenAppleMusic", lyricsOpenAppleMusic),
        ("lyricsToggleSplitHelp", lyricsToggleSplitHelp),
        ("lyricsToggleImmersiveHelp", lyricsToggleImmersiveHelp),
        ("lyricsLoading", lyricsLoading),
        ("lyricsNoSynced", lyricsNoSynced),
        ("lyricsIdleArtist", lyricsIdleArtist),
        ("calendarNewEvent", calendarNewEvent),
        ("calendarBannerPrompt", calendarBannerPrompt),
        ("calendarAuthorizeBtn", calendarAuthorizeBtn),
        ("calendarTitlePlaceholder", calendarTitlePlaceholder),
        ("calendarAdd", calendarAdd),
        ("calendarEmptyDay", calendarEmptyDay),
        ("calendarUpcoming", calendarUpcoming),
        ("calendarAllDay", calendarAllDay),
        ("calendarAllDayShort", calendarAllDayShort),
        ("calendarSoon", calendarSoon),
        ("calendarUntitled", calendarUntitled),
        ("calendarLocalLocation", calendarLocalLocation),
        ("calendarPermissionError", calendarPermissionError),
        ("trayAirDropAll", trayAirDropAll),
        ("trayClearHistory", trayClearHistory),
        ("trayNewPocketPlaceholder", trayNewPocketPlaceholder),
        ("trayCreate", trayCreate),
        ("trayEmptyDropTitle", trayEmptyDropTitle),
        ("trayEmptyDropSubtitle", trayEmptyDropSubtitle),
        ("trayPickFiles", trayPickFiles),
        ("traySearchPlaceholder", traySearchPlaceholder),
        ("trayEmptyClipboard", trayEmptyClipboard),
        ("trayFileFallback", trayFileFallback),
        ("trayDefaultPocket", trayDefaultPocket),
        ("trayDesignPocket", trayDesignPocket),
        ("traySharePocket", traySharePocket),
        ("clipAll", clipAll),
        ("clipText", clipText),
        ("clipLink", clipLink),
        ("clipCode", clipCode),
        ("clipFile", clipFile),
        ("timeJustNow", timeJustNow),
        ("agentsEmptyMessage", agentsEmptyMessage),
        ("agentsQuotaHint", agentsQuotaHint),
        ("agentsCopyHookBtn", agentsCopyHookBtn),
        ("agentsCopiedHookBtn", agentsCopiedHookBtn),
        ("agentsStatusIdle", agentsStatusIdle),
        ("agentsStatusThinking", agentsStatusThinking),
        ("agentsStatusWaiting", agentsStatusWaiting),
        ("agentsStatusEditing", agentsStatusEditing),
        ("agentsStatusRunning", agentsStatusRunning),
        ("agentsStatusDetected", agentsStatusDetected),
        ("agentsStepDoneFallback", agentsStepDoneFallback),
        ("agentsDetectedDetail", agentsDetectedDetail),
        ("agentsSessionInProgress", agentsSessionInProgress),
        ("agentsApprovalApproved", agentsApprovalApproved),
        ("agentsApprovalDenied", agentsApprovalDenied),
        ("agentsApproveShort", agentsApproveShort),
        ("agentsBridgeCopiedTitle", agentsBridgeCopiedTitle),
        ("prompterNewScript", prompterNewScript),
        ("prompterImportFile", prompterImportFile),
        ("prompterImportClipboard", prompterImportClipboard),
        ("prompterEditCurrent", prompterEditCurrent),
        ("prompterFinishEdit", prompterFinishEdit),
        ("prompterDeleteScript", prompterDeleteScript),
        ("prompterEdit", prompterEdit),
        ("prompterDone", prompterDone),
        ("prompterScrollMode", prompterScrollMode),
        ("prompterVoiceMode", prompterVoiceMode),
        ("prompterLockHelpLocked", prompterLockHelpLocked),
        ("prompterLockHelpUnlocked", prompterLockHelpUnlocked),
        ("prompterEmptyTitle", prompterEmptyTitle),
        ("prompterEmptySubtitle", prompterEmptySubtitle),
        ("prompterStartWriting", prompterStartWriting),
        ("prompterCountdownHint", prompterCountdownHint),
        ("prompterStart", prompterStart),
        ("prompterListening", prompterListening),
        ("prompterDefaultScriptTitle", prompterDefaultScriptTitle),
        ("prompterClipboardScriptTitle", prompterClipboardScriptTitle),
        ("prompterOpenPanelTitle", prompterOpenPanelTitle),
        ("prompterVoiceOff", prompterVoiceOff),
        ("prompterVoiceNoMicPerm", prompterVoiceNoMicPerm),
        ("prompterVoiceRequesting", prompterVoiceRequesting),
        ("prompterVoiceNoMic", prompterVoiceNoMic),
        ("prompterVoiceActive", prompterVoiceActive),
        ("prompterVoiceError", prompterVoiceError),
        ("widgetsSyncReminders", widgetsSyncReminders),
        ("widgetsSyncing", widgetsSyncing),
        ("widgetsAddTodoPlaceholder", widgetsAddTodoPlaceholder),
        ("widgetsEmptyTodos", widgetsEmptyTodos),
        ("widgetsNotesPlaceholder", widgetsNotesPlaceholder),
        ("widgetsFocus25", widgetsFocus25),
        ("widgetsAirDropTray", widgetsAirDropTray),
        ("widgetsClearClipboard", widgetsClearClipboard),
        ("mirrorOff", mirrorOff),
        ("mirrorNatural", mirrorNatural),
        ("mirrorWarm", mirrorWarm),
        ("mirrorCool", mirrorCool),
        ("mirrorReconnect", mirrorReconnect),
        ("mirrorOpenPermissions", mirrorOpenPermissions),
        ("mirrorPrivacyBadge", mirrorPrivacyBadge),
        ("mirrorRingLight", mirrorRingLight),
        ("mirrorStatusIdle", mirrorStatusIdle),
        ("mirrorStatusConnecting", mirrorStatusConnecting),
        ("mirrorStatusRequesting", mirrorStatusRequesting),
        ("mirrorStatusDenied", mirrorStatusDenied),
        ("mirrorStatusRequestDenied", mirrorStatusRequestDenied),
        ("mirrorStatusUnavailable", mirrorStatusUnavailable),
        ("mirrorStatusClosedPrivacy", mirrorStatusClosedPrivacy),
        ("mirrorStatusReconnecting", mirrorStatusReconnecting),
        ("mirrorStatusRunning", mirrorStatusRunning),
        ("mirrorStatusNoFront", mirrorStatusNoFront),
        ("mirrorStatusFailedStart", mirrorStatusFailedStart),
        ("toastAirDropEmptyTitle", toastAirDropEmptyTitle),
        ("toastAirDropEmptySub", toastAirDropEmptySub),
        ("toastAirDropOpening", toastAirDropOpening),
        ("toastAirDropUnavailable", toastAirDropUnavailable),
        ("toastAirDropCopiedFallback", toastAirDropCopiedFallback),
        ("toastClipboardCopied", toastClipboardCopied),
        ("toastClipboardCleared", toastClipboardCleared),
        ("toastClipboardKeptPinned", toastClipboardKeptPinned),
        ("toastSnippetSaved", toastSnippetSaved),
        ("toastConvertFailed", toastConvertFailed),
        ("toastRemindersDenied", toastRemindersDenied),
        ("toastRemindersDeniedSub", toastRemindersDeniedSub),
        ("toastRemindersUpToDate", toastRemindersUpToDate),
        ("toastRemindersSource", toastRemindersSource),
        ("toastRemindersFailed", toastRemindersFailed),
        ("toastRunningShortcut", toastRunningShortcut),
        ("toastPomodoroPinned", toastPomodoroPinned),
        ("toastPomodoroDoneSub", toastPomodoroDoneSub),
        ("errImageLoad", errImageLoad),
        ("errImageEncoder", errImageEncoder),
        ("errImageEncode", errImageEncode),
        ("errPDFSave", errPDFSave),
        ("errPDFContext", errPDFContext),
        ("errExportSession", errExportSession)
    ]
}
