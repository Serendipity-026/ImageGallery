//
//  CellContextMenuModifier.swift
//  ImageGallery
//
//  V3.6.37: cell contextMenu 抽出独立 ViewModifier（V3.6.17/6.23 type-check timeout 教训）
//  V4.39.0: 从 PhotoGridView.swift 拆出独立文件
//    PhotoGridView 1180 → 580 行（V4.10.0 ContentView 拆分模式延续）
//    PBXFileSystemSynchronizedRootGroup 自动同步——无需改 pbxproj
//
//  V6.29.3: 3-tier grouping (视图 / 编辑 / 分享 / 删除)
//    之前: 8 个 flat items + 3 dividers (Move/Tags/Copy/Finder/Share/Rotate/Rating/Delete)
//    现在: 3 submenu groups + 2 standalone (Share + Delete) — 视觉层级更清晰
//  V6.95.15 (V-5 T4): contextMenu 视觉锤强化
//    - SwiftUI `Menu` builder 不支持 Section header (contextMenu 顶层是 @ViewBuilder, 只能放
//      Button/Menu/Divider/Text/ShareLink/Toggle), 所以保留 submenu 隐式分组 (Photos 真版范式)
//    - 视图/编辑/分享 三组视觉锤强化: ShareLink 前加显式 Divider, submenu label 已经是 icon+text
//    - 死 Divider 清理: V6.38.1 删 Delete 后, line 191 Divider 孤儿, 一并清理
//
//  分组逻辑 (跟 Photos.app 行为对齐):
//  - 视图 (View): 视觉变换 — 旋转 + 评分 (submenu)
//  - 编辑 (Edit): 数据操作 — 移动到 + 标签 + 复制 + Finder (submenu + items)
//  - 分享 (Share): ShareLink (standalone, macOS pattern)
//  - 删除 (Delete): destructive button (standalone, macOS pattern, role: .destructive 红色)
//
//  cell 右键菜单：移动到文件夹 / 管理标签 / 复制 / 在 Finder 中显示 / 收藏 / 删除
//

import SwiftUI
import SwiftData
import AppKit
import UniformTypeIdentifiers  // V6.20.3: UTType for pasteboard UTI detection

struct CellContextMenuModifier: ViewModifier {
    let photo: Photo
    let folders: [Folder]
    let allTags: [Tag]
    // V6.376 (P2 #2 修复 #7 — closure 路径): rating + tag save 修复
    //   修复前: inline photo.rating = n + modelContext.saveWithLog() 静默, save 失败无 toast
    //   修复后: modelContext.saveWithLog(onError:) + NotificationCenter.post(.photoMetadataUpdateFailed) 信号
    //     ContentView 监听 → present(GalleryError.photoMetadataUpdateFailed) toast
    //   范式: 跟 V6.94.1 onMarkup 同源 (NotificationCenter 信号, 0 4 层 plumbing)
    //   修复 0 业务行为变化: rating + tag 业务跟 V6.35.3/V6.95.53 一致
    //   修正 #7 决策点 5 site 修复候选, V6.376 (rating + tag, 4 site) + V6.378 (folder, 2 site) = 全部完成
    let modelContext: ModelContext  // V6.376/V6.378: 修复后保留 (folder move sites 需)
    // V6.38.1 (Phase 1): showingDeleteConfirm + onDelete 移除 — 删除从右键菜单搬到 ⌘⌫
    // V6.22.1 (P2 #2): rotate closures — ContentView 传 { model.rotateSelected(clockwise: ...) }
    let onOpen: () -> Void
    let onShowInfo: () -> Void
    let onDelete: () -> Void
    let onRotateLeft: () -> Void
    let onRotateRight: () -> Void
    let onMarkup: () -> Void

    func body(content: Content) -> some View {
        content.contextMenu {
            Button {
                onOpen()
            } label: {
                Label(Copy.contextMenuOpen, systemImage: IconNames.photo)
            }

            Button {
                let wasFavorite = photo.isFavoriteComputed
                photo.rating = wasFavorite ? 0 : 5
                modelContext.saveWithLog { error in
                    NotificationCenter.default.post(
                        name: .photoMetadataUpdateFailed,
                        object: PhotoMetadataUpdateError(
                            operation: wasFavorite ? .clearRating : .setRating,
                            underlying: error
                        )
                    )
                }
            } label: {
                Label(
                    photo.isFavoriteComputed ? Copy.contextMenuUnfavorite : Copy.contextMenuFavorite,
                    systemImage: photo.isFavoriteComputed ? IconNames.heartFill : IconNames.heart
                )
            }

            Button {
                onShowInfo()
            } label: {
                Label(Copy.contextMenuShowInfo, systemImage: IconNames.infoCircle)
            }

            Divider()

            // MARK: - V6.29.3: 视图组 — 视觉变换 (旋转 + 评分)
            Menu {
                // V6.22.1 (P2 #2): 旋转子菜单 — 左旋 / 右旋 90° (Photos.app 范式)
                Menu {
                    Button {
                        onRotateLeft()
                    } label: {
                        Label(Copy.contextMenuRotateLeft, systemImage: IconNames.rotateLeft)
                    }
                    Button {
                        onRotateRight()
                    } label: {
                        Label(Copy.contextMenuRotateRight, systemImage: IconNames.rotateRight)
                    }
                } label: {
                    Label(Copy.contextMenuRotateSubmenu, systemImage: IconNames.rotateRight)
                }

                // V5.7: 砍"收藏"按钮——合并到评分（5 星 = 收藏）
                //   评分子菜单: 1-5 星 + 清除评分
                Menu {
                    ForEach(1...5, id: \.self) { n in
                        Button {
                            // V6.376 (P2 #2 修复 #7): inline save 修复
                            //   修复前: photo.rating = n + modelContext.saveWithLog() 静默
                            //   修复后: photo.rating = n + modelContext.saveWithLog(onError:) 发 NotificationCenter
                            //     ContentView 监听 → present(GalleryError.photoMetadataUpdateFailed(operation: .setRating, ...)) toast
                            photo.rating = n
                            modelContext.saveWithLog { error in
                                NotificationCenter.default.post(
                                    name: .photoMetadataUpdateFailed,
                                    object: PhotoMetadataUpdateError(operation: .setRating, underlying: error)
                                )
                            }
                        } label: {
                            if photo.rating == n {
                                Label(Copy.ratingStars(n), systemImage: IconNames.starFill)
                            } else {
                                Label(Copy.ratingStars(n), systemImage: n == 5 ? IconNames.starFill : "star")
                            }
                        }
                    }
                    Divider()
                    Button {
                        // V6.376 (P2 #2 修复 #7): inline save 修复
                        //   修复前: photo.rating = 0 + modelContext.saveWithLog() 静默
                        //   修复后: photo.rating = 0 + modelContext.saveWithLog(onError:) 发 NotificationCenter
                        //     ContentView 监听 → present(GalleryError.photoMetadataUpdateFailed(operation: .clearRating, ...)) toast
                        photo.rating = 0
                        modelContext.saveWithLog { error in
                            NotificationCenter.default.post(
                                name: .photoMetadataUpdateFailed,
                                object: PhotoMetadataUpdateError(operation: .clearRating, underlying: error)
                            )
                        }
                    } label: {
                        if photo.rating == 0 {
                            Label(Copy.clearRating, systemImage: IconNames.checkmark)
                        } else {
                            Text(Copy.clearRating)
                        }
                    }
                } label: {
                    Label(Copy.ratingCategory, systemImage: photo.rating > 0 ? IconNames.starFill : "star")
                }
                Divider()
                Button {
                    onMarkup()
                } label: {
                    Label(Copy.markupMenu, systemImage: IconNames.pencilTipCropCircle)
                }
            } label: {
                Label(Copy.contextMenuViewSubmenu, systemImage: IconNames.eye)
            }

            // MARK: - V6.29.3: 编辑组 — 数据操作 (移动 + 标签 + 复制 + Finder)
            Menu {
                Menu {
                    Button {
                        // V6.378 (P2 #2 修复 #7 follow-up): 修正 folder move save 失败 toast
                        //   修复前: photo.folder = nil + modelContext.saveWithLog() 静默, save 失败 0 toast
                        //   修复后: photo.folder = nil + modelContext.saveWithLog(onError:) 发 NotificationCenter
                        //     ContentView 监听 → present(GalleryError.photoFolderMoveFailed(operation: .remove, folderName: nil, ...)) toast
                        //   范式: 跟 V6.376 photoMetadataUpdateFailed 同源 (NotificationCenter 信号, 0 4 层 plumbing)
                        //   folderName: nil (remove 不需要 folder name)
                        photo.folder = nil
                        modelContext.saveWithLog { error in
                            NotificationCenter.default.post(
                                name: .photoFolderMoveFailed,
                                object: PhotoFolderMoveError(operation: .remove, folderName: nil, underlying: error)
                            )
                        }
                    } label: {
                        Label(Copy.removeFromFolder, systemImage: IconNames.tray)
                    }
                    if !folders.isEmpty {
                        Divider()
                    }
                    ForEach(folders) { folder in
                        Button {
                            // V6.378 (P2 #2 修复 #7 follow-up): 修正 folder assign save 失败 toast
                            //   修复前: photo.folder = folder + modelContext.saveWithLog() 静默, save 失败 0 toast
                            //   修复后: photo.folder = folder + modelContext.saveWithLog(onError:) 发 NotificationCenter
                            //     ContentView 监听 → present(GalleryError.photoFolderMoveFailed(operation: .assign, folderName: folder.name, ...)) toast
                            //   范式: 跟 V6.376 photoMetadataUpdateFailed 同源 (NotificationCenter 信号, 0 4 层 plumbing)
                            //   folderName: folder.name (assign 需要 folder name, 用户想知道哪个 folder 失败)
                            photo.folder = folder
                            modelContext.saveWithLog { error in
                                NotificationCenter.default.post(
                                    name: .photoFolderMoveFailed,
                                    object: PhotoFolderMoveError(operation: .assign, folderName: folder.name, underlying: error)
                                )
                            }
                        } label: {
                            if photo.folder?.id == folder.id {
                                Label(folder.name, systemImage: IconNames.checkmark)
                            } else {
                                Text(folder.name)
                            }
                        }
                    }
                } label: {
                    Label(Copy.addToAlbum, systemImage: IconNames.folder)
                }

                Menu {
                    ForEach(allTags) { tag in
                        Button {
                            // V6.376 (P2 #2 修复 #7): inline toggle + save 修复
                            //   修复前: toggleTag(tag, photo) + modelContext.saveWithLog() 静默 (PhotoThumbnailView+Body L291 注入)
                            //   修复后: inline toggle + modelContext.saveWithLog(onError:) 发 NotificationCenter
                            //     ContentView 监听 → present(GalleryError.photoMetadataUpdateFailed(operation: .addTag/.removeTag, ...)) toast
                            //   toggle 业务: 跟 V6.95.53 修复前 一致 (已含 remove, 未含 append)
                            if let index = photo.tags.firstIndex(where: { $0.id == tag.id }) {
                                photo.tags.remove(at: index)
                                modelContext.saveWithLog { error in
                                    NotificationCenter.default.post(
                                        name: .photoMetadataUpdateFailed,
                                        object: PhotoMetadataUpdateError(operation: .removeTag, underlying: error)
                                    )
                                }
                            } else {
                                photo.tags.append(tag)
                                modelContext.saveWithLog { error in
                                    NotificationCenter.default.post(
                                        name: .photoMetadataUpdateFailed,
                                        object: PhotoMetadataUpdateError(operation: .addTag, underlying: error)
                                    )
                                }
                            }
                        } label: {
                            if photo.tags.contains(where: { $0.id == tag.id }) {
                                Label(tag.name, systemImage: IconNames.checkmark)
                            } else {
                                Text(tag.name)
                            }
                        }
                    }
                } label: {
                    Label(Copy.manageTags, systemImage: IconNames.tag)
                }

                Divider()

                // V4.16.0: 复制 + 在 Finder 中显示（macOS Photos 标配）
                Button {
                    // V4.16.0: 复制单张图片到剪贴板（photo.fileURL promise）
                    //   V6.20.3 (code audit fix #8): 用 NSPasteboardItem 多 type 替 writeObjects([URL as NSURL])
                    //   之前 `setData(data, forType: .png)` 错误标 .png 类型 (jpg/heic 不一定是 png)
                    //   同步读 file Data 阻塞主线程 (50MB RAW 卡 UI)
                    //   修: 只声明 fileURL promise + image UTI, 不读 file bytes
                    //   接受方 (Finder/Photoshop/Preview) 自己 lazy load
                    let pasteboard = NSPasteboard.general
                    pasteboard.clearContents()
                    let item = NSPasteboardItem()
                    item.setString(photo.fileURL.absoluteString, forType: NSPasteboard.PasteboardType.fileURL)
                    if let uti = UTType(filenameExtension: photo.fileURL.pathExtension.lowercased()),
                       uti.conforms(to: .image) {
                        item.setString(photo.fileURL.absoluteString, forType: NSPasteboard.PasteboardType(uti.identifier))
                    }
                    pasteboard.writeObjects([item])
                } label: {
                    Label(Copy.copyAction, systemImage: IconNames.docOnDoc)
                }

                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([photo.fileURL])
                } label: {
                    Label(Copy.revealInFinder, systemImage: IconNames.folder)
                }

                // V6.446 (P2 polish, 2026-07-05): 复制文件名 (纯文本) — 跟 macOS Finder "Copy Filename" 范式
                //   之前 Copy.action 按钮 (V4.16.0) 复制的是 fileURL promise + image UTI — Finder / PS / Preview 能粘出图
                //   但 macOS 用户的"复制文件名"操作 (Finder 右键 → Quick Actions) 是把纯文本文件名粘到终端/邮件/聊天
                //   改: 加独立 "复制文件名" button, NSPasteboard.general setString(photo.filename)
                //   跟现有 复制 button 互补: 复制 (fileURL promise) vs 复制文件名 (纯文本) — Photos.app 右键也是 2 项独立
                //   视觉: doc.text SF Symbol (跟 doc.on.doc 区分 — doc.on.doc 表多 file promise, doc.text 表纯文本)
                Button {
                    let pasteboard = NSPasteboard.general
                    pasteboard.clearContents()
                    pasteboard.setString(photo.filename, forType: .string)
                } label: {
                    Label(Copy.copyFilename, systemImage: IconNames.docText)
                }
            } label: {
                Label(Copy.contextMenuEdit, systemImage: IconNames.squareAndPencil)
            }

            // MARK: - V6.95.15 (V-5 T4): 视图/编辑 submenu → 分享 显式分隔
            //   Photos 真版范式: 三组之间 (视图/编辑/分享) 用 Divider 强化视觉层级
            //   之前靠 submenu label 隐式分组, 现在加显式 Divider 让 3-tier 视觉锤更明确
            Divider()

            // MARK: - V6.29.3: 分享 (standalone — macOS ShareLink 范式)
            //   ShareLink 不放进 submenu — macOS 习惯: 分享按钮始终是独立 item
            //   (放 submenu 反而让用户多一层点击)
            //   V6.95.15: ShareLink 是 system NSSharingService 包装, 视觉锤够, 不加 .tint 修饰
            ShareLink(
                item: photo.fileURL,
                preview: SharePreview(
                    photo.filename,
                    image: Image(systemName: IconNames.photo)
                )
            ) {
                Label(Copy.contextMenuShare, systemImage: IconNames.squareAndArrowUp)
            }

            Divider()

            Button(role: .destructive) {
                onDelete()
            } label: {
                Label(Copy.delete, systemImage: IconNames.trash)
            }

            // 右键删除走同一条确认链: caller 先单选当前 photo, 再调 GridViewModel.handleDelete().
            // 这样菜单补齐 macOS 图片管理常见项, 同时保留现有 confirmationDialog / undo 语义.
        }
    }
}
