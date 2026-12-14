import { pool } from "../../../config/dbconfig.js";

export class OrgAssignmentsRepository {
  static async listAssignments(organizerId: string, status?: string) {
    const params: unknown[] = [organizerId];
    let statusFilter = "";
    if (status) {
      statusFilter = ` AND pa."status" = $2`;
      params.push(status);
    }

    const result = await pool.query(
      `SELECT
         pa."assignmentId",
         pa."providerId",
         pa."organizerId",
         pa."assignedAt",
         pa."status",
         u."name" AS "providerName",
         u."email" AS "providerEmail",
         u."phone" AS "providerPhone",
         pr."providerType",
         pr."specialization",
         pr."licenseNumber",
         pr."qualification",
         pr."experienceYears",
         pr."verificationStatus",
         pr."profilePictureUrl"
       FROM public."ProviderAssignment" pa
       JOIN public."Provider" pr ON pr."userId" = pa."providerId"
       JOIN public."User" u ON u."userId" = pr."userId"
       WHERE pa."organizerId" = $1 ${statusFilter}
       ORDER BY pa."assignedAt" DESC`,
      params,
    );
    return result.rows;
  }

  static async createAssignment(organizerId: string, providerId: string) {
    const providerCheck = await pool.query(
      `SELECT pr."userId", pr."verificationStatus"
       FROM public."Provider" pr
       JOIN public."User" u ON u."userId" = pr."userId"
       WHERE pr."userId" = $1 AND u."status" = 'Active'`,
      [providerId],
    );
    if (providerCheck.rows.length === 0) {
      throw {
        status: 404,
        message: "Provider not found",
        code: "PROVIDER_NOT_FOUND",
      };
    }
    if (providerCheck.rows[0].verificationStatus !== "Approved") {
      throw {
        status: 400,
        message: "Provider must be verified before assignment",
        code: "PROVIDER_NOT_VERIFIED",
      };
    }

    const result = await pool.query(
      `INSERT INTO public."ProviderAssignment"
         ("providerId", "organizerId", "status")
       VALUES ($1, $2, 'Pending')
       ON CONFLICT ("providerId", "organizerId") DO NOTHING
       RETURNING *`,
      [providerId, organizerId],
    );

    if (result.rows.length === 0) {
      throw {
        status: 409,
        message: "Provider already assigned to this organization",
        code: "ASSIGNMENT_EXISTS",
      };
    }
    return result.rows[0];
  }

  static async updateAssignmentStatus(
    organizerId: string,
    assignmentId: number,
    status: "Pending" | "Approved" | "Rejected" | "Ended",
  ) {
    const allowedFrom: Record<string, string[]> = {
      Pending: ["Approved", "Rejected"],
      Approved: ["Ended"],
      Rejected: [],
      Ended: [],
    };

    const current = await pool.query(
      `SELECT "status" FROM public."ProviderAssignment"
       WHERE "assignmentId" = $1 AND "organizerId" = $2`,
      [assignmentId, organizerId],
    );
    if (current.rows.length === 0) {
      return null;
    }

    const from = current.rows[0].status as string;
    const allowed = allowedFrom[from] || [];
    if (!allowed.includes(status)) {
      throw {
        status: 400,
        message: `Cannot transition assignment from ${from} to ${status}`,
        code: "INVALID_ASSIGNMENT_TRANSITION",
      };
    }

    const result = await pool.query(
      `UPDATE public."ProviderAssignment"
       SET "status" = $1
       WHERE "assignmentId" = $2 AND "organizerId" = $3
       RETURNING *`,
      [status, assignmentId, organizerId],
    );
    return result.rows[0] || null;
  }

}
