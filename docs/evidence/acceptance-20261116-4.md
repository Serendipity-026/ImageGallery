# 验收结论 accept-20261116-225005

| 结果 | Stage | 耗时 | 备注 |
|---|---|---|---|
| PASS | 规范: git diff --check | 1s |  |
| PASS | 静态分析: run-static-analysis.py | 22s |  |
| PASS | 扫描器自测: scripts/tests | 7s |  |
| PASS | 编译测试产物: build-for-testing | 29s |  |
| PASS | 单元/集成测试: ImageGalleryTests | 34s | ImageGalleryTests: PASS  total=1019 passed=1018 failed=0 skipped=1 0m32s |
| FAIL | UI 测试: ImageGalleryUITests | 935s | xcodebuild=65 parse=1 |
| PASS | Release 构建 | 44s |  |
| PASS | 发布门禁: release-gate.rb | 1s |  |

总体：**有失败**

- 单元结果包：`/var/folders/q8/mdr0mc4d0qd5dj2trmvfnk7m0000gn/T//ImageGallery-accept-20261116-225005/Unit.xcresult`

- UI 结果包：`/var/folders/q8/mdr0mc4d0qd5dj2trmvfnk7m0000gn/T//ImageGallery-accept-20261116-225005/UI.xcresult`
