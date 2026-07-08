//
//  PhotoStats.swift
//  ImageGallery
//
//  PhotoStats 顶层 file (V6.156 拆 4 file, 主 file 收口, 27 行)
//    - PhotoStats.swift (本 file, 27 行): 头 + enum PhotoStats {} + import Foundation
//    - PhotoStats+Basic.swift (V6.156.1, 38 行): 段 1 (过滤) + 段 2 (聚合)
//      - trashed (active, 回收站过滤) + totalSize (active, 所有照片总字节数)
//    - PhotoStats+Relations.swift (V6.156.2, 67 行): 段 3 (重复图) + 段 4 (关系) + 段 5 (剩余天数)
//      - duplicateGroups + inLibraryCount + daysUntilPurge
//    - PhotoStats+Filter.swift (V6.156.3, 105 行): 段 6 (综合筛选)
//      - filtered 综合管线 + folder/tag/shape/rating filter + groupByDate 段头
//    - PhotoStats+Grouping.swift (V6.156.4, 151 行): 段 7+8+9 (智能文件夹+helper+日期) + struct DateGroup
//      - smartFolderCount + 4 helper + groupByDate + struct DateGroup
//
//  V6.156 拆 4 file (4 commit 拆法):
//    V6.156.1: 抽 段 1+2 → +Basic.swift (主 file 324 → 301, -7%)
//    V6.156.2: 抽 段 3+4+5 → +Relations.swift (主 file 301 → 250, -17%)
//    V6.156.3: 抽 段 6 → +Filter.swift (主 file 250 → 161, -36%)
//    V6.156.4: 抽 段 7+8+9+DateGroup → +Grouping.swift (主 file 161 → 27, -83%)
//
//  范式: 纯 enum extension 段抽到独立 file, 跟 V6.144 / V6.154 / V6.155 范式一致
//    0 业务逻辑改动, 0 调用方变化 (PhotoStats.trashed / .filtered / .groupByDate / DateGroup 直接访问不变)
//
import Foundation

enum PhotoStats {}
