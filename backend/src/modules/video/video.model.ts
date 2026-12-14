import { pool } from "../../config/dbconfig.js";

/**
 * Uses the existing public."VideoRecording" table supplied by the project schema.
 * No schema changes or CREATE TABLE statements are required by this module.
 * The table's storageUrl is the private Supabase object path; playback URLs are
 * generated as short-lived signed URLs by StorageService.
 */

export interface CreateVideoRecordingInput {
  appointmentId: number;
  livekitEgressId?: string | null;
  storageUrl?: string | null;
  status?: string;
  rawPayload?: unknown;
}

export class VideoRecordingModel {
  static async create(data: CreateVideoRecordingInput) {
    const configuredRetentionDays = Number(process.env.RECORDING_RETENTION_DAYS ?? 10);
    const retentionDays = Number.isFinite(configuredRetentionDays) && configuredRetentionDays > 0
      ? Math.floor(configuredRetentionDays)
      : 10;
    const result = await pool.query(
      `INSERT INTO public."VideoRecording"
         ("appointmentId", "livekitEgressId", "storageUrl", "status", "rawPayload", "expiresAt")
       VALUES ($1, $2, $3, $4, $5, NOW() + ($6::int * INTERVAL '1 day'))
       RETURNING *`,
      [
        data.appointmentId,
        data.livekitEgressId ?? null,
        data.storageUrl ?? null,
        data.status ?? "processing",
        data.rawPayload ? JSON.stringify(data.rawPayload) : null,
        retentionDays,
      ],
    );
    return result.rows[0];
  }

  static async findById(recordingId: string | number) {
    const result = await pool.query(
      `SELECT "recordingId", "appointmentId", "livekitEgressId", "status", "createdAt", "updatedAt" FROM public."VideoRecording" WHERE "recordingId" = $1`, 
      [recordingId],
    );
    return result.rows[0] || null;
  }

  static async list(filters?: { appointmentId?: number }) {
    const params: unknown[] = [];
    let sql = `SELECT "recordingId", "appointmentId", "livekitEgressId", "status", "createdAt", "updatedAt" FROM public."VideoRecording"`;
    if (filters?.appointmentId) {
      params.push(filters.appointmentId);
      sql += ` WHERE "appointmentId" = $1`;
    }
    sql += ` ORDER BY "createdAt" DESC LIMIT 100`;
    const result = await pool.query(sql, params);
    return result.rows;
  }

  static async updateStatus(
    recordingId: number | string,
    status: string,
    storageUrl?: string | null,
  ) {
    const result = await pool.query(
      `UPDATE public."VideoRecording"
       SET "status" = $2,
           "storageUrl" = COALESCE($3, "storageUrl"),
           "updatedAt" = NOW()
       WHERE "recordingId" = $1
       RETURNING *`,
      [recordingId, status, storageUrl ?? null],
    );
    return result.rows[0] || null;
  }
}
