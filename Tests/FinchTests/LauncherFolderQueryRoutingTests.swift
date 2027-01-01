import Testing
@testable import FinchKit

@Suite("Launcher local folder query routing")
struct LauncherFolderQueryRoutingTests {
    @Test("The screenshot question and common translations target Downloads", arguments: [
        "电脑的下载文件夹有什么",
        "我电脑里的下载文件夹里都有哪些文件？",
        "帮我看看下载目录里有些什么",
        "幫我看看電腦的下載資料夾裡有哪些檔案？",
        "列出下載資料夾裡的所有檔案",
        "What's in my Downloads folder?",
        "Could you show me the contents of the Downloads folder?",
        "Please list files in Downloads.",
        "ダウンロードフォルダには何が入っていますか？",
        "このMacのダウンロードフォルダーの中のファイルを見せてください",
    ])
    func downloads(_ query: String) {
        #expect(LauncherFolderQueryRouting.intent(for: query) == .downloads)
    }

    @Test("Desktop and Documents requests identify the right local folder")
    func commonFolders() {
        for (query, expected): (String, LauncherFolderQueryRouting.Folder) in [
            ("桌面上有什么", .desktop),
            ("What files are on my desktop?", .desktop),
            ("デスクトップに何がある？", .desktop),
            ("请列出文稿中的文件", .documents),
            ("列出文件資料夾裡的內容", .documents),
            ("list documents", .documents),
            ("書類フォルダの中身を表示して", .documents),
        ] {
            #expect(LauncherFolderQueryRouting.intent(for: query) == expected, Comment(rawValue: query))
        }
    }

    @Test("Explicit paths are preserved without treating web or relative addresses as folders")
    func exactPaths() {
        #expect(LauncherFolderQueryRouting.intent(for: "What’s in ~/Downloads/Work Notes?") == .path("~/Downloads/Work Notes"))
        #expect(LauncherFolderQueryRouting.intent(for: "list files in '/tmp/Work and Home'") == .path("/tmp/Work and Home"))
        #expect(LauncherFolderQueryRouting.intent(for: "列出「~/下载/项目文件」里的文件") == .path("~/下载/项目文件"))
        #expect(LauncherFolderQueryRouting.intent(for: #"「/tmp/folder.」の中身を見せて"#) == .path("/tmp/folder."))
        #expect(LauncherFolderQueryRouting.intent(for: "list files in https://example.org/Downloads") == nil)
        #expect(LauncherFolderQueryRouting.intent(for: "list files in ../Downloads") == nil)
        #expect(LauncherFolderQueryRouting.intent(for: "list files in //host/share") == nil)
        #expect(LauncherFolderQueryRouting.intent(for: "list /tmp and open Safari") == nil)
    }

    @Test("Explanations, open requests, ambiguous names and multi-step requests remain outside the listing route", arguments: [
        "如何查看下载文件夹？", "下载文件夹是什么？", "电脑的下载文件夹在哪里", "帮我打开下载文件夹",
        "查看文件夹", "看看文件", "下载文件夹",
        "What's in Downloads and Desktop?", "List Downloads and then delete old files",
        "How do I check the Downloads folder?", "Is Downloads a default Mac folder?", "Open Desktop",
        "ダウンロードフォルダの中身を表示する方法は何ですか？", "このフォルダを見せてください",
    ])
    func ignoresOtherQueries(_ query: String) {
        #expect(LauncherFolderQueryRouting.intent(for: query) == nil)
    }
}
