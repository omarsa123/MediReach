import { pool } from "../../config/dbconfig.js";

/**
 * جدول مقترح (نفّذه في Supabase / Postgres):
 *
 * CREATE TABLE IF NOT EXISTS public."VideoRecording" (
 *   "recordingId"   SERIAL PRIMARY KEY,
 *   "appointmentId" INTEGER NOT NULL REFERENCES public."Appointment"("appointmentId"),
 *   "livekitEgressId" TEXT,
 *   "storageUrl"    TEXT,
 *   "status"        TEXT NOT NULL DEFAULT 'processing', -- processing | ready | failed
 *   "rawPayload"    JSONB,
 *   "createdAt"     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
 *   "updatedAt"     TIMESTAMPTZ NOT NULL DEFAULT NOW()
 * );
 *
 * CREATE INDEX IF NOT EXISTS idx_video_recording_appointment
 *   ON public."VideoRecording" ("appointmentId");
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
