//
//  PhotoStatsDateGroupingTests.swift
//  ImageGalleryTests
//
//  V6.95.1 (audit C19 follow-up): groupByDate + bucketKey 单元测试
//
//  上下文: 之前审计 V2 误判 "PhotoStats 0 测试"; 实际已有 56+ @Test 覆盖 16/18 公开方法
//  缺口: groupByDate + bucketKey (V4.37.0+ V6.37.1) 业务核心 — timeline 视图分组
//
//  设计:
//  - 纯函数 + 直接构造 Photo + 注入 fixed Calendar/now (确定性)
//  - 6 个 bucket 分支全覆盖: today / yesterday / thisWeek / thisMonth / thisYear (X月) / X年
//  - 同 bucket 内排序: importedAt 降序
//  - 返回顺序: sortKey 降序 (最新组在前)
//

import Testing
import Foundation
@testable import ImageGallery

struct PhotoStatsDateGroupingTests {

    // MARK: - Helpers

    /// 固定 now: 2026-06-15 12:00:00 UTC (周一)
    ///  避免时区/夏令时对 isDateInToday/isDateInYesterday 干扰
    private static let fixedNow: Date = {
        var c = DateComponents()
        c.year = 2026; c.month = 6; c.day = 15
        c.hour = 12; c.minute = 0; c.second = 0
        c.timeZone = TimeZone(identifier: "UTC")!
        return Calendar(identifier: .gregorian).date(from: c)!
    }()

    /// 固定 calendar: Gregorian + UTC + Monday-first
    private static let fixedCalendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        c.firstWeekday = 2  // Monday
        return c
    }()

    private func makePhoto(importedAt: Date) -> Photo {
        let p = Photo(
            filename: "t_\(abs(importedAt.timeIntervalSince1970.hashValue)).jpg",
            fileURL: URL(fileURLWithPath: "/tmp/PhotoStatsDateGroupingTest_\(UUID().uuidString).jpg"),
            fileSize: 0,
            width: 100,
            height: 100
        )
        p.importedAt = importedAt
        return p
    }

    private func date(daysAgo: Int, hour: Int = 12) -> Date {
        let base = Self.fixedNow
        let d = Self.fixedCalendar.date(byAdding: .day, value: -daysAgo, to: base)!
        var c = Self.fixedCalendar.dateComponents([.year, .month, .day], from: d)
        c.hour = hour
        return Self.fixedCalendar.date(from: c)!
    }

    private func date(yearsAgo: Int, month: Int, day: Int = 15) -> Date {
        var c = DateComponents()
        c.year = 2026 - yearsAgo; c.month = month; c.day = day
        c.hour = 12; c.timeZone = TimeZone(identifier: "UTC")
        return Self.fixedCalendar.date(from: c)!
    }

    // MARK: - groupByDate

    @Test func emptyPhotosReturnsEmpty() {
        let groups = PhotoStats.groupByDate([], now: Self.fixedNow, calendar: Self.fixedCalendar)
        #expect(groups.isEmpty)
    }

    @Test func todayBucket() {
        let photo = makePhoto(importedAt: date(daysAgo: 0, hour: 9))
        let groups = PhotoStats.groupByDate([photo], now: Self.fixedNow, calendar: Self.fixedCalendar)
        #expect(groups.count == 1)
        #expect(groups[0].id == "today")
        #expect(groups[0].label == TestCopy.string("dateSectionToday"))
        #expect(groups[0].photos.count == 1)
    }

    @Test func yesterdayBucket() {
        let photo = makePhoto(importedAt: date(daysAgo: 1, hour: 9))
        let groups = PhotoStats.groupByDate([photo], now: Self.fixedNow, calendar: Self.fixedCalendar)
        #expect(groups.count == 1)
        #expect(groups[0].id == "yesterday")
        #expect(groups[0].label == TestCopy.string("dateSectionYesterday"))
    }

    @Test func thisWeekBucket() {
        // 3 天前 = 本周 (但不是今天/昨天)
        let photo = makePhoto(importedAt: date(daysAgo: 3, hour: 12))
        let groups = PhotoStats.groupByDate([photo], now: Self.fixedNow, calendar: Self.fixedCalendar)
        #expect(groups.count == 1)
        #expect(groups[0].id == "thisWeek")
        #expect(groups[0].label == TestCopy.string("dateSectionThisWeek"))
    }

    @Test func thisMonthBucket() {
        // 10 天前 = 本月但不在 7 天内
        let photo = makePhoto(importedAt: date(daysAgo: 10, hour: 12))
        let groups = PhotoStats.groupByDate([photo], now: Self.fixedNow, calendar: Self.fixedCalendar)
        #expect(groups.count == 1)
        #expect(groups[0].id == "thisMonth")
        #expect(groups[0].label == TestCopy.string("dateSectionThisMonth"))
    }

    @Test func thisYearBucket() {
        // 2 个月前 = 今年但不同月
        let photo = makePhoto(importedAt: date(yearsAgo: 0, month: 4, day: 15))
        let groups = PhotoStats.groupByDate([photo], now: Self.fixedNow, calendar: Self.fixedCalendar)
        #expect(groups.count == 1)
        // 4 月份 label: "4 月"
        #expect(groups[0].label == TestCopy.format("dateSectionMonthLabel", 4))
        #expect(groups[0].id.hasPrefix("2026-"))
    }

    @Test func previousYearBucket() {
        // 去年 8 月 — bucketKey 不同年 path 返回 id="YYYY" (不细分到月)
        // V6.166.16 (P0 fix): label 走 Copy.Models.dateSectionYearLabel(2025) i18n 格式 "%lld 年"
        //   %lld 走 locale-aware thousand separator, zh-Hans 返 "2,025 年" (测试环境是 zh-Hans),
        //   en_US 返 "2025 年". 测 label 跟 Copy.Models.dateSectionYearLabel(2025) 一致 (跟 V6.95.x 范式)
        let photo = makePhoto(importedAt: date(yearsAgo: 1, month: 8, day: 15))
        let groups = PhotoStats.groupByDate([photo], now: Self.fixedNow, calendar: Self.fixedCalendar)
        #expect(groups.count == 1)
        #expect(groups[0].id == "2025")
        // label = Copy.Models.dateSectionYearLabel(2025) — i18n, 不 hardcode 文案
        #expect(groups[0].label == Copy.Models.dateSectionYearLabel(2025))
    }

    @Test func multiplePhotosSameBucket() {
        // 同一天 2 张 → 1 个 bucket 装 2 张
        let p1 = makePhoto(importedAt: date(daysAgo: 0, hour: 9))
        let p2 = makePhoto(importedAt: date(daysAgo: 0, hour: 18))
        let groups = PhotoStats.groupByDate([p1, p2], now: Self.fixedNow, calendar: Self.fixedCalendar)
        #expect(groups.count == 1)
        #expect(groups[0].id == "today")
        #expect(groups[0].photos.count == 2)
        // bucket 内按 importedAt 降序: 18 点 在 9 点 之前
        #expect(groups[0].photos[0].id == p2.id)
        #expect(groups[0].photos[1].id == p1.id)
    }

    @Test func multipleBucketsSortedNewestFirst() {
        // today / yesterday / thisWeek / thisMonth / thisYear / 去年
        let photos = [
            makePhoto(importedAt: date(yearsAgo: 1, month: 8)),   // 去年
            makePhoto(importedAt: date(daysAgo: 0, hour: 9)),     // today
            makePhoto(importedAt: date(daysAgo: 3)),              // thisWeek
            makePhoto(importedAt: date(daysAgo: 10)),             // thisMonth
            makePhoto(importedAt: date(daysAgo: 1, hour: 9)),    // yesterday
            makePhoto(importedAt: date(yearsAgo: 0, month: 4)),  // thisYear
        ]
        let groups = PhotoStats.groupByDate(photos, now: Self.fixedNow, calendar: Self.fixedCalendar)
        // 6 个不同 bucket
        #expect(groups.count == 6)
        // sortKey 降序: today → yesterday → thisWeek → thisMonth → 4月 → 去年
        #expect(groups[0].id == "today")
        #expect(groups[1].id == "yesterday")
        #expect(groups[2].id == "thisWeek")
        #expect(groups[3].id == "thisMonth")
        #expect(groups[4].id == "2026-04")
        #expect(groups[5].id == "2025")
    }

    @Test func photosAllInOneBucket() {
        // 5 张全部在 thisWeek (1-6 天前)
        let photos = (1...5).map { makePhoto(importedAt: date(daysAgo: $0, hour: 10)) }
        let groups = PhotoStats.groupByDate(photos, now: Self.fixedNow, calendar: Self.fixedCalendar)
        // 3 张在 thisWeek (1天/昨天 + 3天/4天/5天), 2 张在 thisMonth (6天+ 但 isDateInYesterday 会排除 6 天前)
        // 实际: 1天=昨天, 2天=本周, 3天=本周, 4天=本周, 5天=本周
        // → 2 个 buckets (yesterday, thisWeek)
        #expect(groups.count == 2)
        #expect(groups[0].id == "yesterday")
        #expect(groups[1].id == "thisWeek")
        // thisWeek bucket 装 4 张
        #expect(groups[1].photos.count == 4)
    }

    // MARK: - 跟 i18n 无关性 (Copy 是 zh-CN 默认, 测 label 而非 i18n 值)

    @Test func dateSectionLabelsMatchCopyDefaults() {
        // 直接验证 PhotoStats 内部调用 Copy.dateSection* 正确
        // (Copy 是 String Catalog 驱动, 这里测 default value 防字符串漂移)
        let todayPhoto = makePhoto(importedAt: date(daysAgo: 0))
        let yesterdayPhoto = makePhoto(importedAt: date(daysAgo: 1))
        let thisWeekPhoto = makePhoto(importedAt: date(daysAgo: 3))
        let thisMonthPhoto = makePhoto(importedAt: date(daysAgo: 10))

        let groups = PhotoStats.groupByDate(
            [todayPhoto, yesterdayPhoto, thisWeekPhoto, thisMonthPhoto],
            now: Self.fixedNow,
            calendar: Self.fixedCalendar
        )

        let labelByID = Dictionary(uniqueKeysWithValues: groups.map { ($0.id, $0.label) })
        #expect(labelByID["today"] == Copy.Models.dateSectionToday)
        #expect(labelByID["yesterday"] == Copy.Models.dateSectionYesterday)
        #expect(labelByID["thisWeek"] == Copy.Models.dateSectionThisWeek)
        #expect(labelByID["thisMonth"] == Copy.Models.dateSectionThisMonth)
    }

    @Test func dateGroupingUsesPersistedCaptureDate() {
        let photo = makePhoto(importedAt: date(daysAgo: 20))
        let metadata = PhotoMetadata(
            photoID: photo.id,
            capturedAt: date(daysAgo: 0),
            captureDateSource: .exifOriginal
        )
        let groups = PhotoStats.groupByDate(
            [photo],
            now: Self.fixedNow,
            calendar: Self.fixedCalendar,
            metadataByPhotoID: [photo.id: PhotoMetadataSnapshot(metadata: metadata)]
        )
        #expect(groups.map(\.id) == ["today"])
    }
}
