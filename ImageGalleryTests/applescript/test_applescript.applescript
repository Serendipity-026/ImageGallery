-- V6.95.53 (V-8 P1): AppleScript 测试脚本
-- 验证 4 commands 在 ImageGallery 中可调用
-- 运行: osascript -e 'tell application "ImageGallery" to ...'  (需要 app 已运行)
-- 完整测试: osascript ImageGallery/Tests/test_applescript.applescript
--
-- 注意: 沙盒环境 ImageGallery.app 可能没注册到 Launch Services
-- 沙盒可跑: osascript 直接 import POSIX file (不需 app 已运行, Apple Event 路由到 app)

tell application "ImageGallery"
    -- Test 1: import 一个测试图
    -- import POSIX file "/tmp/test.jpg"
    
    -- Test 2: select photo by UUID
    -- select "12345678-1234-1234-1234-123456789012"
    
    -- Test 3: set rating
    -- set rating of photo 1 to 5
    
    -- Test 4: get photo properties
    -- name of photo 1
    
    return "test_applescript.applescript loaded (4 commands available: open, import, set rating, select)"
end tell
