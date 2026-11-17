# 验收结论 accept-20261116-221211

| 结果 | Stage | 耗时 | 备注 |
|---|---|---|---|
| PASS | 规范: git diff --check | 0s |  |
| PASS | 静态分析: run-static-analysis.py | 22s |  |
| PASS | 扫描器自测: scripts/tests | 7s |  |
| PASS | 编译测试产物: build-for-testing | 27s |  |
| PASS | 单元/集成测试: ImageGalleryTests | 25s | ImageGalleryTests: PASS  total=1018 passed=1017 failed=0 skipped=1 0m23s |
| FAIL | UI 测试: ImageGalleryUITests | 895s | xcodebuild=65 parse=1 |
| PASS | Release 构建 | 44s |  |
| PASS | 发布门禁: release-gate.rb | 1s |  |

总体：**有失败**

- 单元结果包：`/var/folders/q8/mdr0mc4d0qd5dj2trmvfnk7m0000gn/T//ImageGallery-accept-20261116-221211/Unit.xcresult`
