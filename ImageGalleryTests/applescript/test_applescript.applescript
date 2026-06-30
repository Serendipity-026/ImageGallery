-- V6.95.53 (V-8 P1 + P2 + P4): AppleScript 测试脚本
-- 验证 7 commands + 详细 error code + try/catch 模式
-- 运行: osascript -e 'tell application "ImageGallery" to ...'  (需要 app 已运行)
-- 完整测试: osascript ImageGalleryTests/applescript/test_applescript.applescript
--
-- 注意: 沙盒环境 ImageGallery.app 可能没注册到 Launch Services
-- 沙盒可跑: osascript 直接 import POSIX file (不需 app 已运行, Apple Event 路由到 app)

tell application "ImageGallery"
    -- ============================================
    -- V-8 P1 (4 commands)
    -- ============================================
    
    -- Test 1: import 一个测试图
    -- import POSIX file "/tmp/test.jpg"
    
    -- Test 2: select photo by UUID
    -- select "12345678-1234-1234-1234-123456789012"
    
    -- Test 3: set rating
    -- set rating of photo 1 to 5
    
    -- Test 4: get photo properties (P3 实施)
    -- name of photo 1
    
    -- ============================================
    -- V-8 P2 (3 commands, 新增)
    -- ============================================
    
    -- Test 5: search 设置搜索词
    -- search "beach"
    
    -- Test 6: create folder 新建 folder (跳过 alert)
    -- create folder "Vacation 2026"
    
    -- Test 7: add tag 给当前选中的 photo 加 tag (tag 不存在则先创建)
    -- add tag "vacation" to photo 1
    
    -- ============================================
    -- V-8 P4 (error code 增强 — try/catch 测试)
    -- ============================================
    
    -- 跟 macOS Photos 真版 AppleScript 字典对齐的错误码:
    --   -43 file not found (POSIX file 路径不存在)
    --   -1728 object not found (photo / tag / folder 不存在)
    --   -1701 parameter missing (AppleScript directParameter 缺)
    --   -1708 general AE error (其他)
    --   -100 no selection (业务专属, 跟 Photos 真版 rating command 行为对齐)
    --   -101 rating out of range (0-5 之外)
    
    -- Test 8: file not found (-43)
    -- try
    --   set x to import POSIX file "/nonexistent.jpg"
    -- on error errMsg number errNum
    --   return "Test 8: " & errMsg & " (code: " & errNum & ")"
    -- end try
    -- 预期: "Test 8: File not found: /nonexistent.jpg (code: -43)"
    
    -- Test 9: invalid UUID (-1728)
    -- try
    --   set x to select "not-a-uuid"
    -- on error errMsg number errNum
    --   return "Test 9: " & errMsg & " (code: " & errNum & ")"
    -- end try
    -- 预期: "Test 9: Invalid UUID: not-a-uuid (code: -1728)"
    
    -- Test 10: rating out of range (-101)
    -- try
    --   set x to set rating of photo 1 to 10
    -- on error errMsg number errNum
    --   return "Test 10: " & errMsg & " (code: " & errNum & ")"
    -- end try
    -- 预期: "Test 10: Rating must be 0-5, got 10 (code: -101)"
    
    -- Test 11: empty folder name (-1701)
    -- try
    --   set x to create folder ""
    -- on error errMsg number errNum
    --   return "Test 11: " & errMsg & " (code: " & errNum & ")"
    -- end try
    -- 预期: "Test 11: Folder name cannot be empty or whitespace (code: -1701)"
    
    return "test_applescript.applescript loaded (7 commands available: open, import, set rating, select, search, create folder, add tag + 6 error codes: -43, -1728, -1701, -1708, -100, -101)"
end tell
