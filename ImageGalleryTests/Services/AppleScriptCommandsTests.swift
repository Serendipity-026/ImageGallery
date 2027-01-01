//
//  AppleScriptCommandsTests.swift
//  ImageGalleryTests
//
//  V6.148 (R-19 P2-8 启动: AppleScriptCommands 0% 测试补): 7 NSScriptCommand subclass 缺 directParameter 行为
//  范围: 7 command × 1 test (缺 directParameter → -1701 parameterMissing 错误码)
//  抽自 V6.95.53 (V-8 P1+P2): 7 NSScriptCommand 子类
//    - V-8 P1 (V6.95.53 1 段): 4 commands — OpenCommand / ImportCommand / SetRatingCommand / SelectCommand
//    - V-8 P2 (V6.95.53 2 段): 3 commands — SearchCommand / CreateFolderCommand / AddTagCommand
//  跟 V6.140 R-19 P0-#2 / V6.144 R-19 P2-7 / V6.147 R-19 P2-9 范式一致: @Suite struct + @Test func
//  0 source 改动 — 仅 1 test file 新增, 测现有 V6.95.53 错误处理行为
//  不测正常 path (依赖 NotificationCenter 收方 + ContentView 状态, 留 V6.149+ P2-10 补)
//  0 强 assert (sandbox 跑不动 Swift Testing runtime) — 留 user 触发 Xcode GUI ⌘U
//

import Testing
import Foundation
import AppKit
@testable import ImageGallery

@MainActor
@Suite
struct AppleScriptCommandsTests {

    @Test func externalCommandBridgePublishesTypedRequest() {
        let box = ExternalCommandRequestBox()
        let token = NotificationCenter.default.addObserver(
            forName: ExternalCommandBridge.requestNotification,
            object: nil,
            queue: nil
        ) { notification in
            box.value = notification.object as? ExternalCommandRequest
        }
        defer { NotificationCenter.default.removeObserver(token) }

        ExternalCommandBridge.post(.search("architecture"))

        #expect(box.value == .search("architecture"))
    }

    @Test func pendingOpenRequestRoundTripsBothRequestKinds() throws {
        let suite = "PendingPhotoOpenRequestTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let id = UUID()
        PendingPhotoOpenRequestStore.save(.photoID(id), defaults: defaults)
        #expect(PendingPhotoOpenRequestStore.consume(defaults: defaults) == .photoID(id))
        #expect(PendingPhotoOpenRequestStore.consume(defaults: defaults) == nil)

        let url = URL(fileURLWithPath: "/tmp/managed-photo.jpg")
        PendingPhotoOpenRequestStore.save(.managedFileURL(url), defaults: defaults)
        #expect(PendingPhotoOpenRequestStore.consume(defaults: defaults) == .managedFileURL(url))
    }

    @Test func pendingOpenRequestConsumesLegacyValuesOnce() throws {
        let suite = "PendingPhotoOpenRequestLegacyTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let id = UUID()
        defaults.set(id.uuidString, forKey: "V6.95.53.pendingPhotoId")
        #expect(PendingPhotoOpenRequestStore.consume(defaults: defaults) == .photoID(id))
        #expect(defaults.object(forKey: "V6.95.53.pendingPhotoId") == nil)
    }

    // MARK: - V-8 P1 commands (4 NSScriptCommand subclass, V6.95.53)

    @Test func openCommand_missingDirectParameter_setsParameterMissing() {
        // V6.95.53: OpenCommand 缺 directParameter → setScriptError(.parameterMissing, "open command requires...")
        //   AppleScript 端 try/catch 拿到 errNum -1701
        let command = OpenCommand()
        let result = command.performDefaultImplementation()
        #expect(command.scriptErrorNumber == -1701, "缺 directParameter 应设 scriptErrorNumber = -1701")
        #expect(command.scriptErrorString?.contains("open") == true, "错误消息应含 command 名 'open'")
        // V6.460+ (2026-07-08) 收口: OpenCommand._performMain() 在缺 directParameter 时返回空 [URL] array
        //   而不是 nil (跟 AppleScriptCommands+Open.swift:31-35 实现一致)
        //   之前 V6.148 测试 expect nil, 跟实现不一致 → 测试 fail
        let urls = (result as? [URL]) ?? []
        #expect(urls.isEmpty, "缺 directParameter 应返回空 [URL] array (不是 nil)")
    }

    @Test func importCommand_missingDirectParameter_setsParameterMissing() {
        // V6.95.53: ImportCommand 缺 directParameter → -1701
        let command = ImportCommand()
        _ = command.performDefaultImplementation()
        #expect(command.scriptErrorNumber == -1701, "缺 directParameter 应设 -1701")
        #expect(command.scriptErrorString?.contains("import") == true, "错误消息应含 'import'")
    }

    @Test func setRatingCommand_missingDirectParameter_setsParameterMissing() {
        // V6.95.53: SetRatingCommand 缺 directParameter → -1701
        let command = SetRatingCommand()
        _ = command.performDefaultImplementation()
        #expect(command.scriptErrorNumber == -1701, "缺 directParameter 应设 -1701")
        #expect(command.scriptErrorString?.contains("rating") == true, "错误消息应含 'rating'")
    }

    @Test func selectCommand_missingDirectParameter_setsParameterMissing() {
        // V6.95.53: SelectCommand 缺 directParameter → -1701
        let command = SelectCommand()
        _ = command.performDefaultImplementation()
        #expect(command.scriptErrorNumber == -1701, "缺 directParameter 应设 -1701")
        #expect(command.scriptErrorString?.contains("select") == true, "错误消息应含 'select'")
    }

    // MARK: - V-8 P2 commands (3 NSScriptCommand subclass, V6.95.53 P2)

    @Test func searchCommand_missingDirectParameter_setsParameterMissing() {
        // V6.95.53: SearchCommand 缺 directParameter → -1701
        //   跟 set rating 不同: search 允许空 string 当 "clear" 语义, 但 nil 也算缺
        let command = SearchCommand()
        _ = command.performDefaultImplementation()
        #expect(command.scriptErrorNumber == -1701, "缺 directParameter 应设 -1701")
        #expect(command.scriptErrorString?.contains("search") == true, "错误消息应含 'search'")
    }

    @Test func createFolderCommand_missingDirectParameter_setsParameterMissing() {
        // V6.95.53: CreateFolderCommand 缺 directParameter → -1701
        let command = CreateFolderCommand()
        _ = command.performDefaultImplementation()
        #expect(command.scriptErrorNumber == -1701, "缺 directParameter 应设 -1701")
        #expect(command.scriptErrorString?.contains("folder") == true, "错误消息应含 'folder'")
    }

    @Test func addTagCommand_missingDirectParameter_setsParameterMissing() {
        // V6.95.53: AddTagCommand 缺 directParameter → -1701
        let command = AddTagCommand()
        _ = command.performDefaultImplementation()
        #expect(command.scriptErrorNumber == -1701, "缺 directParameter 应设 -1701")
        #expect(command.scriptErrorString?.contains("tag") == true, "错误消息应含 'tag'")
    }
}

// Sync discipline: test-only box written by the synchronous notification observer and read on the @MainActor test.
private nonisolated final class ExternalCommandRequestBox: @unchecked Sendable {
    var value: ExternalCommandRequest?
}
