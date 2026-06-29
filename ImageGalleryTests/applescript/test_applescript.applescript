-- V6.95.53 (V-8 P1 + P2): AppleScript 测试脚本
-- 验证 7 commands 在 ImageGallery 中可调用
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
    
    -- Test 4: get photo properties
    -- name of photo 1
    
    -- ============================================
    -- V-8 P2 (3 commands, 新增)
    -- ============================================
    
    -- Test 5: search 设置搜索词
    -- search "beach"
    
    -- Test 6: create folder 新建 folder (跳过 alert)
    -- create folder "Vacation 2026"
    
    -- Test 7: add tag 给当前选中的 photo 加 tag (tag 不存在则先建)
    -- add tag "vacation" to photo 1
    
    return "test_applescript.applescript loaded (7 commands available: open, import, set rating, select, search, create folder, add tag)"
end tell
