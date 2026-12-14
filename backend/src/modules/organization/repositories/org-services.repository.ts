import { pool } from "../../../config/dbconfig.js";
import type { CreateOrganizerServiceInput, UpdateOrganizerServiceInput } from "../organization.types.js";

export class OrgServicesRepository {
  static async listOrganizerServices(organizerId: string) {
    const result = await pool.query(
      `SELECT
         os."organizerServiceId",
         os."organizerId",
         os."serviceId",
         os."price",
         os."durationMinutes",
         os."details",
         os."isActive",
         s."name" AS "serviceName",
         s."description" AS "serviceDescription",
         s."serviceType",
         s."isAvailable"
       FROM public."OrganizerService" os
       JOIN public."Service" s ON s."serviceId" = os."serviceId"
       WHERE os."organizerId" = $1
       ORDER BY os."organizerServiceId" ASC`,
      [organizerId],
    );
    return result.rows;
  }

  static async createOrganizerService(
    organizerId: string,
    input: CreateOrganizerServiceInput,
  ) {
    if (input.price < 0) {
      throw {
        status: 400,
        message: "Price must be >= 0",
        code: "INVALID_PRICE",
      };
    }
    if (!input.durationMinutes || input.durationMinutes <= 0) {
      throw {
        status: 400,
        message: "durationMinutes must be > 0",
        code: "INVALID_DURATION",
      };
    }

    const serviceCheck = await pool.query(
      `SELECT "serviceId", "isAvailable" FROM public."Service" WHERE "serviceId" = $1`,
      [input.serviceId],
    );
    if (serviceCheck.rows.length === 0) {
      throw {
        status: 404,
        message: "Service not found",
        code: "SERVICE_NOT_FOUND",
      };
    }

    try {
      const result = await pool.query(
        `INSERT INTO public."OrganizerService"
           ("organizerId", "serviceId", "price", "durationMinutes", "details", "isActive")
         VALUES ($1, $2, $3, $4, $5, $6)
         RETURNING *`,
        [
          organizerId,
          input.serviceId,
          input.price,
          input.durationMinutes,
          input.details ?? null,
          input.isActive !== false,
        ],
      );
      return result.rows[0];
    } catch (err: any) {
      if (err?.code === "23505") {
        throw {
          status: 409,
          message: "This service is already linked to the organization",
          code: "ORG_SERVICE_EXISTS",
        };
      }
      throw err;
    }
  }

  static async updateOrganizerService(
    organizerId: string,
    organizerServiceId: number,
    input: UpdateOrganizerServiceInput,
  ) {
    const fields: string[] = [];
    const values: unknown[] = [];
    let idx = 1;

    if (input.price !== undefined) {
      if (input.price < 0) {
        throw {
          status: 400,
          message: "Price must be >= 0",
          code: "INVALID_PRICE",
        };
      }
      fields.push(`"price" = $${idx++}`);
      values.push(input.price);
    }
    if (input.durationMinutes !== undefined) {
      if (input.durationMinutes <= 0) {
        throw {
          status: 400,
          message: "durationMinutes must be > 0",
          code: "INVALID_DURATION",
        };
      }
      fields.push(`"durationMinutes" = $${idx++}`);
      values.push(input.durationMinutes);
    }
    if (input.details !== undefined) {
      fields.push(`"details" = $${idx++}`);
      values.push(input.details);
    }
    if (input.isActive !== undefined) {
      fields.push(`"isActive" = $${idx++}`);
      values.push(input.isActive);
    }

    if (fields.length === 0) {
      throw { status: 400, message: "No fields to update", code: "NO_FIELDS" };
    }

    values.push(organizerServiceId, organizerId);
    const result = await pool.query(
      `UPDATE public."OrganizerService"
       SET ${fields.join(", ")}
       WHERE "organizerServiceId" = $${idx++} AND "organizerId" = $${idx}
       RETURNING *`,
      values,
    );
    return result.rows[0] || null;
  }

  static async deleteOrganizerService(
    organizerId: string,
    organizerServiceId: number,
  ) {
    // Soft-delete preferred: deactivate
    const result = await pool.query(
      `UPDATE public."OrganizerService"
       SET "isActive" = FALSE
       WHERE "organizerServiceId" = $1 AND "organizerId" = $2
       RETURNING *`,
      [organizerServiceId, organizerId],
    );
    return result.rows[0] || null;
  }

}
