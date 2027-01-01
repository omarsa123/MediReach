import { pool } from "../config/dbconfig.js";
import { StorageService } from "./storage.service.js";

export class RecordingRetentionService {
  static async cleanupExpired(): Promise<number> {
    const result = await pool.query(
      `SELECT "recordingId", "storageUrl" FROM public."VideoRecording"
       WHERE "expiresAt" IS NOT NULL AND "expiresAt" <= NOW()
         AND "deletedAt" IS NULL AND "complaintHold" = FALSE AND "status" = 'ready'
       ORDER BY "expiresAt" ASC LIMIT 50`,
    );
    let deleted = 0;
    for (const row of result.rows) {
      try {
        if (row.storageUrl) await StorageService.deleteRecording(row.storageUrl);
        await pool.query(
          `UPDATE public."VideoRecording" SET "deletedAt" = NOW(), "status" = 'deleted', "storageUrl" = NULL, "rawPayload" = NULL, "updatedAt" = NOW() WHERE "recordingId" = $1 AND "deletedAt" IS NULL AND "complaintHold" = FALSE`,
          [row.recordingId],
        );
        deleted += 1;
      } catch (error) {
        console.error(`[RecordingRetention] Failed to delete recording ${row.recordingId}:`, error);
      }
    }
    return deleted;
  }
}
