import { pool } from "../../config/dbconfig.js";

export interface ChatMessageInput {
  appointmentId: number;
  senderId: string;
  message: string;
}

export class ChatModel {
  /**
   * حفظ رسالة جديدة في قاعدة البيانات
   */
  static async saveMessage(data: ChatMessageInput) {
    const result = await pool.query(
      `INSERT INTO public."ChatMessage" ("appointmentId", "senderId", "message")
       VALUES ($1, $2, $3)
       RETURNING "messageId", "appointmentId", "senderId", "message", "createdAt"`,
      [data.appointmentId, data.senderId, data.message.trim()],
    );
    return result.rows[0];
  }

  /**
   * جلب رسائل حجز معين (سجل المحادثة) مع الترتيب الزمني
   */
  static async getMessagesByAppointment(
    appointmentId: number | string,
    limit = 100,
  ) {
    const result = await pool.query(
      `SELECT m."messageId", m."appointmentId", m."senderId", m."message", m."createdAt",
              u."name" AS "senderName", u."profilePictureUrl" AS "senderImage"
       FROM public."ChatMessage" m
       JOIN public."User" u ON u."userId" = m."senderId"
       WHERE m."appointmentId" = $1
       ORDER BY m."createdAt" ASC
       LIMIT $2`,
      [appointmentId, limit],
    );
    return result.rows;
  }

  /**
   * هل أرسل المزود أي رسالة في هذا الحجز؟ (دليل أن الدكتور فتح الشات)
   */
  static async hasProviderStartedChat(
    appointmentId: number | string,
    providerId: string,
  ): Promise<boolean> {
    const result = await pool.query(
      `SELECT 1 FROM public."ChatMessage"
       WHERE "appointmentId" = $1 AND "senderId" = $2
       LIMIT 1`,
      [appointmentId, providerId],
    );
    return (result.rowCount ?? 0) > 0;
  }

  /**
   * حذف كل رسائل حجز معيّن (بعد انتهاء نافذة الشات)
   */
  static async deleteByAppointment(appointmentId: number | string) {
    await pool.query(
      `DELETE FROM public."ChatMessage" WHERE "appointmentId" = $1`,
      [appointmentId],
    );
  }


  static async openChatSession(appointmentId: number | string, providerId: string) {
    const result = await pool.query(
      `INSERT INTO public."ChatSession" ("appointmentId", "openedBy", "deleteAfter")
       SELECT a."appointmentId", $2,
              ((a."appointmentDate" + a."endTime") AT TIME ZONE 'Africa/Cairo') + ($3::int * INTERVAL '1 minute')
       FROM public."Appointment" a WHERE a."appointmentId" = $1
       ON CONFLICT ("appointmentId") DO UPDATE
       SET "openedBy" = EXCLUDED."openedBy", "openedAt" = COALESCE("ChatSession"."openedAt", NOW()), "closedAt" = NULL, "deleteAfter" = EXCLUDED."deleteAfter"
       RETURNING *`,
      [appointmentId, providerId, Number(process.env.CHAT_POST_END_MINUTES ?? 1440)],
    );
    return result.rows[0];
  }

  static async isChatOpened(appointmentId: number | string): Promise<boolean> {
    const result = await pool.query(
      `SELECT 1 FROM public."ChatSession" WHERE "appointmentId" = $1 AND "closedAt" IS NULL LIMIT 1`,
      [appointmentId],
    );
    return (result.rowCount ?? 0) > 0;
  }

  static async cleanupExpiredChats() {
    const client = await pool.connect();
    try {
      await client.query("BEGIN");
      const due = await client.query(
        `SELECT "appointmentId" FROM public."ChatSession"
         WHERE "closedAt" IS NULL AND "deleteAfter" IS NOT NULL AND "deleteAfter" <= NOW()
         LIMIT 100 FOR UPDATE SKIP LOCKED`,
      );
      for (const row of due.rows) {
        await client.query(`DELETE FROM public."ChatMessage" WHERE "appointmentId" = $1`, [row.appointmentId]);
        await client.query(`UPDATE public."ChatSession" SET "closedAt" = NOW() WHERE "appointmentId" = $1`, [row.appointmentId]);
      }
      await client.query("COMMIT");
      return due.rowCount ?? 0;
    } catch (error) {
      await client.query("ROLLBACK");
      throw error;
    } finally { client.release(); }
  }

  /**
   * جلب بيانات الحجز اللازمة للتحقق من صلاحية الشات
   */
  static async getAppointmentChatContext(appointmentId: number | string) {
    const result = await pool.query(
      `SELECT
         a."appointmentId",
         a."patientId",
         a."status",
         a."appointmentDate",
         a."startTime",
         a."endTime",
         pa."providerId"
       FROM public."Appointment" a
       JOIN public."ProviderService" ps ON ps."providerServiceId" = a."providerServiceId"
       JOIN public."ProviderAssignment" pa ON pa."assignmentId" = ps."assignmentId"
       WHERE a."appointmentId" = $1`,
      [appointmentId],
    );
    return result.rows[0] || null;
  }
}
