import { pool } from "../../../config/dbconfig.js";
import {
  cancelAppointmentWithRefund,
  transitionAppointmentStatus,
} from "../../appointment/appointment.service.js";

export class OrgAppointmentsRepository {
  static async listCatalogServices(serviceType?: string) {
    const params: unknown[] = [];
    let typeFilter = "";
    if (serviceType) {
      typeFilter = ` WHERE "serviceType" = $1 AND "isAvailable" = TRUE`;
      params.push(serviceType);
    } else {
      typeFilter = ` WHERE "isAvailable" = TRUE`;
    }
    const result = await pool.query(
      `SELECT "serviceId", "name", "description", "serviceType", "isAvailable"
       FROM public."Service"
       ${typeFilter}
       ORDER BY "serviceType", "name"`,
      params,
    );
    return result.rows;
  }
  // ---------- Appointments for this organization ----------
  static async listAppointments(organizerId: string, status?: string) {
    const params: unknown[] = [organizerId];
    let statusFilter = "";
    if (status) {
      statusFilter = ` AND a."status" = $2`;
      params.push(status);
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
         pa."providerId",
         pu."name" AS "patientName",
         pru."name" AS "providerName"
       FROM public."Appointment" a
       JOIN public."ProviderService" ps ON ps."providerServiceId" = a."providerServiceId"
       JOIN public."OrganizerService" os ON os."organizerServiceId" = ps."organizerServiceId"
       JOIN public."Service" s ON s."serviceId" = os."serviceId"
       JOIN public."ProviderAssignment" pa ON pa."assignmentId" = ps."assignmentId"
       JOIN public."User" pu ON pu."userId" = a."patientId"
       JOIN public."User" pru ON pru."userId" = pa."providerId"
       WHERE pa."organizerId" = $1 ${statusFilter}
       ORDER BY a."appointmentDate" DESC, a."startTime" DESC`,
      params,
    );
    return result.rows;
  }

  static async updateAppointmentStatus(
    organizerId: string,
    appointmentId: string,
    nextStatus: "Confirmed" | "Cancelled",
  ) {
    const ownership = await pool.query(
      `SELECT 1 FROM public."Appointment" a
       JOIN public."ProviderService" ps ON ps."providerServiceId" = a."providerServiceId"
       JOIN public."ProviderAssignment" pa ON pa."assignmentId" = ps."assignmentId"
       WHERE a."appointmentId" = $1 AND pa."organizerId" = $2 LIMIT 1`,
      [appointmentId, organizerId],
    );
    if (!ownership.rows.length) return null;
    if (nextStatus === "Cancelled") {
      const cancellation = await cancelAppointmentWithRefund(
        appointmentId,
        "Organizer",
        100,
      );
      return cancellation.appointment;
    }
    return transitionAppointmentStatus(appointmentId, nextStatus);
  }

  static async getAssignmentById(organizerId: string, assignmentId: number) {
    const result = await pool.query(
      `SELECT
         pa.*,
         u."name" AS "providerName",
         u."email" AS "providerEmail",
         u."phone" AS "providerPhone",
         pr."providerType",
         pr."specialization",
         pr."licenseNumber",
         pr."verificationStatus"
       FROM public."ProviderAssignment" pa
       JOIN public."Provider" pr ON pr."userId" = pa."providerId"
       JOIN public."User" u ON u."userId" = pr."userId"
       WHERE pa."assignmentId" = $1 AND pa."organizerId" = $2`,
      [assignmentId, organizerId],
    );
    return result.rows[0] || null;
  }
  // --- إزالة طبيب من قسم في المستشفى ---
  static async removeProviderFromDepartment(
    hospitalId: string,
    departmentId: number,
    assignmentId: number,
  ) {
    // التأكد أن القسم يتبع لهذه المستشفى
    const dept = await pool.query(
      `SELECT "departmentId" FROM public."Department"
       WHERE "departmentId" = $1 AND "hospitalId" = $2`,
      [departmentId, hospitalId],
    );
    if (dept.rows.length === 0) {
      throw {
        status: 404,
        message: "Department not found in this hospital",
        code: "DEPARTMENT_NOT_FOUND",
      };
    }

    const result = await pool.query(
      `DELETE FROM public."ProviderDepartment"
       WHERE "departmentId" = $1 AND "assignmentId" = $2
       RETURNING *`,
      [departmentId, assignmentId],
    );
    return result.rows[0] || null;
  }

  // --- جلب تقييمات ومراجعات المؤسسة (عبر RateModel أو الاستعلام المباشر) ---
  static async listOrganizationReviews(organizerId: string) {
    const result = await pool.query(
      `SELECT
         r."rateId",
         r."appointmentId",
         r."ratingValue",
         r."comment",
         r."createdAt",
         a."appointmentDate",
         pa."providerId",
         pu."name" AS "patientName",
         pru."name" AS "providerName"
       FROM public."Rate" r
       JOIN public."Appointment" a ON a."appointmentId" = r."appointmentId"
       JOIN public."ProviderService" ps ON ps."providerServiceId" = a."providerServiceId"
       JOIN public."ProviderAssignment" pa ON pa."assignmentId" = ps."assignmentId"
       JOIN public."User" pu ON pu."userId" = a."patientId"
       JOIN public."User" pru ON pru."userId" = pa."providerId"
       WHERE pa."organizerId" = $1
       ORDER BY r."createdAt" DESC`,
      [organizerId],
    );
    return result.rows;
  }

  static async averageOrganizationRating(organizerId: string) {
    const result = await pool.query(
      `SELECT
         COALESCE(AVG(r."ratingValue"), 0)::numeric(3,2) AS "averageRating",
         COUNT(r."rateId")::int AS "totalRatings"
       FROM public."Rate" r
       JOIN public."Appointment" a ON a."appointmentId" = r."appointmentId"
       JOIN public."ProviderService" ps ON ps."providerServiceId" = a."providerServiceId"
       JOIN public."ProviderAssignment" pa ON pa."assignmentId" = ps."assignmentId"
       WHERE pa."organizerId" = $1`,
      [organizerId],
    );
    return result.rows[0];
  }
}
