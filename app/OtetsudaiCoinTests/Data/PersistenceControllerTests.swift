import XCTest
import CoreData
@testable import OtetsudaiCoin

@MainActor
final class PersistenceControllerTests: XCTestCase {

    func test_storeLoadError_isNil_onSuccessfulInMemoryLoad() {
        // in-memory (/dev/null) は正常にロードできるので storeLoadError は nil。
        // テスト/プレビューで誤ってエラー UI が出ないことの保証も兼ねる。
        let controller = PersistenceController(inMemory: true)
        XCTAssertNil(
            controller.storeLoadError,
            "in-memory store should load cleanly; got \(String(describing: controller.storeLoadError))"
        )
    }

    func test_storeLoadError_isNonNil_whenStoreURLIsUnopenable() throws {
        // store URL を「既存ディレクトリ」に向けると SQLite open が失敗する。
        // この経路は load 失敗 + 同期 completion での捕捉を同時に実証する
        // (loadPersistentStores が async だった場合この assert が落ちて気づける)。
        // 特定の NSError domain/code には依存せず「non-nil であること」だけを見る。
        let dirURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: dirURL, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dirURL) }

        let controller = PersistenceController(storeURLOverride: dirURL)

        XCTAssertNotNil(
            controller.storeLoadError,
            "expected a load error when store URL is a directory; storeLoadError=\(String(describing: controller.storeLoadError))"
        )
    }

    // MARK: - 保存に失敗した変更を残さない (#364)

    func test_saveContext_afterFailedSave_nextValidSaveSucceeds() throws {
        // 失敗した変更が viewContext に残ると、以後の保存も同じ検証エラーで失敗し続ける。
        // 記録・支払い・子どもの変更は同じ viewContext を保存するので、1 回の失敗が全部を止める
        let controller = PersistenceController(inMemory: true)
        let context = controller.container.viewContext

        // 必須の関連 (child / helpTask) が無い記録は、保存時の検証で失敗する
        let invalid = CDHelpRecord(context: context)
        invalid.id = UUID()
        invalid.recordedAt = Date()
        XCTAssertThrowsError(try controller.saveContext())

        // その直後の正しい保存は通る
        let child = CDChild(context: context)
        child.id = UUID()
        child.name = "太郎"
        child.themeColor = "#FF5733"
        XCTAssertNoThrow(try controller.saveContext())

        let saved = try context.fetch(CDChild.fetchRequest())
        XCTAssertEqual(saved.map(\.name), ["太郎"])
        XCTAssertFalse(context.hasChanges)
    }

    // MARK: - --in-memory-store (#280)
    // 検証撮影で「記録する」を押しても、Simulator に残る永続ストアを汚さないためのフラグ。
    // フラグ → /dev/null の配線は撮影 (VerificationScreenshotUITests) で確かめる

    #if DEBUG
    func test_shouldUseInMemoryStore_trueWhenFlagPresent() {
        XCTAssertTrue(PersistenceController.shouldUseInMemoryStore(arguments: ["--uitesting", "--in-memory-store"]))
    }

    func test_shouldUseInMemoryStore_falseWithoutFlag() {
        // --uitesting だけでは永続ストアのまま (既存の撮影・UI テストの前提を変えない)
        XCTAssertFalse(PersistenceController.shouldUseInMemoryStore(arguments: ["--uitesting"]))
    }
    #endif
}
