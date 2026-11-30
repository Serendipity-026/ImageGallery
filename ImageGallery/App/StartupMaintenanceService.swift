import Foundation
import SwiftData
import os

enum StartupMaintenanceService {
    static func runMigrations(in container: ModelContainer) {
        do {
            try PhotoMetadataBackfillService.backfillLegacyPhotos(
                in: container.mainContext
            )
        } catch {
            Logger.app.error(
                "V3 metadata migration could not complete; legacy import dates remain available: \(error.localizedDescription, privacy: .private)"
            )
        }

        do {
            _ = try PhotoAlbumMembershipService.backfillLegacyAssignments(
                in: container.mainContext
            )
        } catch {
            Logger.app.error(
                "V4 album membership migration could not complete: \(error.localizedDescription, privacy: .private)"
            )
        }
    }

    static func recoverInterruptedOperations(
        in container: ModelContainer,
        storage: PhotoStorage
    ) {
        guard AppRuntimeEnvironment.shouldRunStartupRecovery() else { return }

        let originalEdits = OriginalEditRetention.recover(storage: storage, container: container)
        if originalEdits.recovered > 0 || originalEdits.retained > 0 {
            Logger.app.info("原片版本恢复完成: recovered=\(originalEdits.recovered, privacy: .public) retained=\(originalEdits.retained, privacy: .public)")
        }

        let importRecovery = ImportOperationJournal.recoverIncompleteOperations(
            storage: storage,
            modelContext: container.mainContext
        )
        if importRecovery.recoveredOperations > 0
            || importRecovery.retainedOperations > 0 {
            Logger.app.info(
                "导入恢复完成: operations=\(importRecovery.recoveredOperations, privacy: .public) deleted=\(importRecovery.deletedOrphanFiles, privacy: .public) retained=\(importRecovery.retainedOperations, privacy: .public)"
            )
        }

        let fileRecovery = FileOperationRecoveryJournal.recoverIncompleteOperations(
            storage: storage,
            modelContext: container.mainContext
        )
        if fileRecovery.recoveredOperations > 0
            || fileRecovery.retainedOperations > 0 {
            Logger.app.info(
                "文件操作恢复完成: operations=\(fileRecovery.recoveredOperations, privacy: .public) retained=\(fileRecovery.retainedOperations, privacy: .public)"
            )
        }
    }
}
