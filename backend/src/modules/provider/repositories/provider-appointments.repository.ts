import { pool } from "../../../config/dbconfig.js";
import {
  cancelAppointmentWithRefund,
  transitionAppointmentStatus,
} from "../../appointment/appointment.service.js";

export class ProviderAppointmentsRepository {
  static async listAppointments(providerId: string, status?: string) {
    const params: unknown[] = [providerId];
    let statusFilter = "";

    if (status) {
      statusFilter = ` AND a."status" = $2`;
      params.push(status.trim());
    }

    const result = await pool.query(
      `SELECT
         a."appointmentId",
         a."patientId",
         a."providerServiceId",
         a."appointmentDate",
         a."startTime",
         a."endTime",
         a."status",
         a."priceAtBooking",
         a."createdAt",
         a."cancelledBy",
         a."visitAddress",
         a."visitNotes",
         ps."deliveryMode",
         s."name" AS "serviceName",
         s."serviceType",
         pu."name" AS "patientName",
         pu."phone" AS "patientPhone",
         p."gender" AS "patientGender",
         p."bloodType" AS "patientBloodType"
       FROM public."Appointment" a
       JOIN public."ProviderService" ps
         ON ps."providerServiceId" = a."providerServiceId"
       JOIN public."OrganizerService" os
         ON os."organizerServiceId" = ps."organizerServiceId"
       JOIN public."Service" s
         ON s."serviceId" = os."serviceId"
       JOIN public."ProviderAssignment" pa
         ON pa."assignmentId" = ps."assignmentId"
       JOIN public."User" pu
         ON pu."userId" = a."patientId"
       JOIN public."Patient" p
         ON p."userId" = a."patientId"
       WHERE pa."providerId" = $1 ${statusFilter}
       ORDER BY a."appointmentDate" DESC, a."startTime" DESC`,
      params,
    );

    return result.rows;
  }

  /**
   * تحديث حالة حجز يخص المزود
   * يتحقق من الملكية ثم يستخدم الانتقالات الآمنة (يمنع Completed → Confirmed مثلاً)
   *
   * العيادة الخاصة (Clinic): الدكتور يقدر يأكد المواعيد بنفسه.
   * المستشفى / المعمل / مركز العلاج: التأكيد من صلاحية المؤسسة.
   */
  static async updateAppointmentStatus(
    providerId: string,
    appointmentId: string,
    nextStatus: "Confirmed" | "InProgress" | "Completed" | "Cancelled",
  ) {
    const ownership = await pool.query(
      `SELECT
         pa."organizerId",
         ps."deliveryMode",
         o."organizerType"
       FROM public."Appointment" a
       JOIN public."ProviderService" ps ON ps."providerServiceId" = a."providerServiceId"
       JOIN public."ProviderAssignment" pa ON pa."assignmentId" = ps."assignmentId"
       JOIN public."Organization" o ON o."userId" = pa."organizerId"
       WHERE a."appointmentId" = $1 AND pa."providerId" = $2
       LIMIT 1`,
      [appointmentId, providerId],
    );
    if (ownership.rows.length === 0) return null;

    const { deliveryMode, organizerType } = ownership.rows[0];
    const isPrivateClinic =
      String(organizerType || "").toLowerCase() === "clinic";

    // المؤسسات الكبيرة فقط هي اللي بتأكد؛ العيادة الخاصة يأكدها الدكتور
    if (nextStatus === "Confirmed" && !isPrivateClinic) {
      throw {
        status: 403,
        message: "The organization must approve appointments for its services",
        code: "ORGANIZATION_APPROVAL_REQUIRED",
      };
    }

    if (
      String(deliveryMode || "").toLowerCase() === "online" &&
      ["InProgress", "Completed"].includes(nextStatus)
    ) {
      throw {
        status: 403,
        message:
          "Online session status is controlled by the video session lifecycle",
        code: "VIDEO_LIFECYCLE_MANAGED",
      };
    }

    if (nextStatus === "Cancelled") {
      const cancellation = await cancelAppointmentWithRefund(
        appointmentId,
        "Provider",
        100,
      );
      return cancellation.appointment;
    }
    return transitionAppointmentStatus(appointmentId, nextStatus);
  }

  /** قائمة الـ Assignments الخاصة بالمزود */
  static async listAssignments(providerId: string) {
    const result = await pool.query(
      `SELECT
         pa."assignmentId",
         pa."organizerId",
         pa."status",
         pa."assignedAt",
         o."organizationName",
         o."organizerType",
         o."address" AS "organizationAddress",
         o."verificationStatus" AS "organizationVerification"
       FROM public."ProviderAssignment" pa
       JOIN public."Organization" o ON o."userId" = pa."organizerId"
       WHERE pa."providerId" = $1
       ORDER BY pa."assignedAt" DESC`,
      [providerId],
    );
    return result.rows;
  }

  /** تفاصيل موعد واحد يخص المزود */
  static async getAppointmentById(providerId: string, appointmentId: string) {
    const result = await pool.query(
      `SELECT
         a.*,
         ps."deliveryMode",
         s."name" AS "serviceName",
         s."serviceType",
         os."price",
         os."durationMinutes",
         pa."organizerId",
         o."organizationName",
         pu."name" AS "patientName",
         pu."phone" AS "patientPhone",
         pu."email" AS "patientEmail",
         p."gender" AS "patientGender",
         p."bloodType" AS "patientBloodType",
         p."birthDate" AS "patientBirthDate",
         p."allergies" AS "patientAllergies",
         p."medicalHistory" AS "patientMedicalHistory"
       FROM public."Appointment" a
       JOIN public."ProviderService" ps ON ps."providerServiceId" = a."providerServiceId"
       JOIN public."OrganizerService" os ON os."organizerServiceId" = ps."organizerServiceId"
       JOIN public."Service" s ON s."serviceId" = os."serviceId"
       JOIN public."ProviderAssignment" pa ON pa."assignmentId" = ps."assignmentId"
       JOIN public."Organization" o ON o."userId" = pa."organizerId"
       JOIN public."User" pu ON pu."userId" = a."patientId"
       JOIN public."Patient" p ON p."userId" = a."patientId"
       WHERE a."appointmentId" = $1 AND pa."providerId" = $2
       LIMIT 1`,
      [appointmentId, providerId],
    );
    return result.rows[0] || null;
  }

  /**
   * قائمة المرضى الذين لديهم علاقة حجز غير ملغاة مع المزود
   * دعم limit/offset بسيط (افتراضي 50)
   */
  static async listPatients(
    providerId: string,
    opts?: { limit?: number; offset?: number },
  ) {
    const limit = Math.min(Math.max(Number(opts?.limit) || 50, 1), 100);
    const offset = Math.max(Number(opts?.offset) || 0, 0);
    const result = await pool.query(
      `SELECT
         p."userId" AS "patientId",
         u."name",
         u."phone",
         u."email",
         p."gender",
         p."bloodType",
         p."birthDate",
         COUNT(a."appointmentId") AS "appointmentCount",
         MAX(a."appointmentDate") AS "lastAppointmentDate"
       FROM public."Appointment" a
       JOIN public."ProviderService" ps ON ps."providerServiceId" = a."providerServiceId"
       JOIN public."ProviderAssignment" pa ON pa."assignmentId" = ps."assignmentId"
       JOIN public."Patient" p ON p."userId" = a."patientId"
       JOIN public."User" u ON u."userId" = a."patientId"
       WHERE pa."providerId" = $1
         AND a."status" NOT IN ('Cancelled')
       GROUP BY p."userId", u."name", u."phone", u."email", p."gender", p."bloodType", p."birthDate"
       ORDER BY MAX(a."appointmentDate") DESC
       LIMIT $2 OFFSET $3`,
      [providerId, limit, offset],
    );
    return result.rows;
  }

  /**
   * ملف مريض واحد + آخر الزيارات
   * العلاقة تُعرَّف بوجود حجز غير ملغى (نفس قاعدة القائمة)
   */
  static async getPatientById(providerId: string, patientId: string) {
    const rel = await pool.query(
      `SELECT 1
       FROM public."Appointment" a
       JOIN public."ProviderService" ps ON ps."providerServiceId" = a."providerServiceId"
       JOIN public."ProviderAssignment" pa ON pa."assignmentId" = ps."assignmentId"
       WHERE pa."providerId" = $1 AND a."patientId" = $2
         AND a."status" NOT IN ('Cancelled')
       LIMIT 1`,
      [providerId, patientId],
    );
    if (rel.rows.length === 0) return null;

    const result = await pool.query(
      `SELECT
         u."userId" AS "patientId",
         u."name",
         u."phone",
         u."email",
         u."address",
         u."profilePictureUrl",
         p."gender",
         p."bloodType",
         p."birthDate",
         p."allergies",
         p."medicalHistory"
       FROM public."User" u
       JOIN public."Patient" p ON p."userId" = u."userId"
       WHERE u."userId" = $1`,
      [patientId],
    );
    if (!result.rows[0]) return null;

    const visits = await pool.query(
      `SELECT
         a."appointmentId",
         a."appointmentDate",
         a."startTime",
         a."endTime",
         a."status",
         ps."deliveryMode",
         s."name" AS "serviceName"
       FROM public."Appointment" a
       JOIN public."ProviderService" ps ON ps."providerServiceId" = a."providerServiceId"
       JOIN public."OrganizerService" os ON os."organizerServiceId" = ps."organizerServiceId"
       JOIN public."Service" s ON s."serviceId" = os."serviceId"
       JOIN public."ProviderAssignment" pa ON pa."assignmentId" = ps."assignmentId"
       WHERE pa."providerId" = $1 AND a."patientId" = $2
         AND a."status" NOT IN ('Cancelled')
       ORDER BY a."appointmentDate" DESC, a."startTime" DESC
       LIMIT 10`,
      [providerId, patientId],
    );

    return {
      ...result.rows[0],
      recentVisits: visits.rows,
    };
  }

  /** لوحة تحكم المزود — إحصائيات أساسية (يوم اليوم بتوقيت القاهرة) */
  static async getDashboard(providerId: string) {
    // تاريخ اليوم بتوقيت مصر بدون الاعتماد على timezone السيرفر/قاعدة البيانات
    const todayResult = await pool.query(
      `SELECT (NOW() AT TIME ZONE 'Africa/Cairo')::date AS "cairoToday"`,
    );
    const cairoToday = todayResult.rows[0]?.cairoToday;

    const stats = await pool.query(
      `SELECT
         COUNT(*) FILTER (WHERE a."status" = 'Pending')   AS "pendingCount",
         COUNT(*) FILTER (WHERE a."status" = 'Confirmed') AS "confirmedCount",
         COUNT(*) FILTER (WHERE a."status" = 'InProgress') AS "inProgressCount",
         COUNT(*) FILTER (WHERE a."status" = 'Completed') AS "completedCount",
         COUNT(*) FILTER (WHERE a."status" = 'Cancelled') AS "cancelledCount",
         COUNT(*) FILTER (WHERE a."appointmentDate" = $2::date AND a."status" NOT IN ('Cancelled')) AS "todayCount",
         COUNT(DISTINCT a."patientId") FILTER (WHERE a."status" NOT IN ('Cancelled')) AS "patientCount"
       FROM public."Appointment" a
       JOIN public."ProviderService" ps ON ps."providerServiceId" = a."providerServiceId"
       JOIN public."ProviderAssignment" pa ON pa."assignmentId" = ps."assignmentId"
       WHERE pa."providerId" = $1`,
      [providerId, cairoToday],
    );

    const rating = await pool.query(
      `SELECT
         COALESCE(AVG(r."ratingValue"), 0)::numeric(3,2) AS "averageRating",
         COUNT(r."rateId") AS "reviewCount"
       FROM public."Rate" r
       JOIN public."Appointment" a ON a."appointmentId" = r."appointmentId"
       JOIN public."ProviderService" ps ON ps."providerServiceId" = a."providerServiceId"
       JOIN public."ProviderAssignment" pa ON pa."assignmentId" = ps."assignmentId"
       WHERE pa."providerId" = $1`,
      [providerId],
    );

    const assignments = await pool.query(
      `SELECT COUNT(*) AS "assignmentCount"
       FROM public."ProviderAssignment"
       WHERE "providerId" = $1 AND "status" = 'Approved'`,
      [providerId],
    );

    return {
      ...stats.rows[0],
      ...rating.rows[0],
      assignmentCount: Number(assignments.rows[0]?.assignmentCount || 0),
    };
  }
}
