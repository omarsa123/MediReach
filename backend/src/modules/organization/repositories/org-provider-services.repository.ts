import { pool } from "../../../config/dbconfig.js";

export class OrgProviderServicesRepository {
  static async listProviderServices(
    organizerId: string,
    assignmentId?: number,
  ) {
    const params: unknown[] = [organizerId];
    let assignmentFilter = "";
    if (assignmentId) {
      assignmentFilter = ` AND ps."assignmentId" = $2`;
      params.push(assignmentId);
    }

    const result = await pool.query(
      `SELECT
         ps."providerServiceId",
         ps."assignmentId",
         ps."organizerId",
         ps."organizerServiceId",
         ps."deliveryMode",
         ps."isActive",
         os."price",
         os."durationMinutes",
         s."name" AS "serviceName",
         s."serviceType",
         pa."providerId",
         u."name" AS "providerName"
       FROM public."ProviderService" ps
       JOIN public."OrganizerService" os
         ON os."organizerServiceId" = ps."organizerServiceId"
        AND os."organizerId" = ps."organizerId"
       JOIN public."Service" s ON s."serviceId" = os."serviceId"
       JOIN public."ProviderAssignment" pa ON pa."assignmentId" = ps."assignmentId"
       JOIN public."User" u ON u."userId" = pa."providerId"
       WHERE ps."organizerId" = $1 ${assignmentFilter}
       ORDER BY ps."providerServiceId" ASC`,
      params,
    );
    return result.rows;
  }

  static async createProviderService(
    organizerId: string,
    data: {
      assignmentId: number;
      organizerServiceId: number;
      deliveryMode: "Online" | "InPerson" | "HomeVisit";
      isActive?: boolean;
    },
  ) {
    // Verify assignment belongs to this org and is approved
    const assignment = await pool.query(
      `SELECT "assignmentId", "status"
       FROM public."ProviderAssignment"
       WHERE "assignmentId" = $1 AND "organizerId" = $2`,
      [data.assignmentId, organizerId],
    );
    if (assignment.rows.length === 0) {
      throw {
        status: 404,
        message: "Assignment not found for this organization",
        code: "ASSIGNMENT_NOT_FOUND",
      };
    }
    if (assignment.rows[0].status !== "Approved") {
      throw {
        status: 400,
        message: "Assignment must be Approved before linking services",
        code: "ASSIGNMENT_NOT_APPROVED",
      };
    }

    const orgService = await pool.query(
      `SELECT "organizerServiceId", "isActive"
       FROM public."OrganizerService"
       WHERE "organizerServiceId" = $1 AND "organizerId" = $2`,
      [data.organizerServiceId, organizerId],
    );
    if (orgService.rows.length === 0) {
      throw {
        status: 404,
        message: "Organizer service not found",
        code: "ORG_SERVICE_NOT_FOUND",
      };
    }

    try {
      const result = await pool.query(
        `INSERT INTO public."ProviderService"
           ("assignmentId", "organizerId", "organizerServiceId", "deliveryMode", "isActive")
         VALUES ($1, $2, $3, $4, $5)
         RETURNING *`,
        [
          data.assignmentId,
          organizerId,
          data.organizerServiceId,
          data.deliveryMode,
          data.isActive !== false,
        ],
      );
      return result.rows[0];
    } catch (err: any) {
      if (err?.code === "23505") {
        throw {
          status: 409,
          message: "This provider service + delivery mode already exists",
          code: "PROVIDER_SERVICE_EXISTS",
        };
      }
      throw err;
    }
  }

  static async updateProviderService(
    organizerId: string,
    providerServiceId: number,
    data: { deliveryMode?: string; isActive?: boolean },
  ) {
    const fields: string[] = [];
    const values: unknown[] = [];
    let idx = 1;

    if (data.deliveryMode !== undefined) {
      fields.push(`"deliveryMode" = $${idx++}`);
      values.push(data.deliveryMode);
    }
    if (data.isActive !== undefined) {
      fields.push(`"isActive" = $${idx++}`);
      values.push(data.isActive);
    }
    if (fields.length === 0) {
      throw { status: 400, message: "No fields to update", code: "NO_FIELDS" };
    }

    values.push(providerServiceId, organizerId);
    const result = await pool.query(
      `UPDATE public."ProviderService"
       SET ${fields.join(", ")}
       WHERE "providerServiceId" = $${idx++} AND "organizerId" = $${idx}
       RETURNING *`,
      values,
    );
    return result.rows[0] || null;
  }

}
