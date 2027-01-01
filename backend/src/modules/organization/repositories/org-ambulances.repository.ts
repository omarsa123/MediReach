import { pool } from "../../../config/dbconfig.js";
import type { CreateAmbulanceInput } from "../organization.types.js";

export class OrgAmbulancesRepository {
  static async listAmbulances(hospitalId: string) {
    const result = await pool.query(
      `SELECT "ambulanceId", "hospitalId", "plateNumber", "status"
       FROM public."Ambulance"
       WHERE "hospitalId" = $1
       ORDER BY "ambulanceId" ASC`,
      [hospitalId],
    );
    return result.rows;
  }

  static async createAmbulance(
    hospitalId: string,
    input: CreateAmbulanceInput,
  ) {
    const hospital = await pool.query(
      `SELECT h."userId", h."offersAmbulanceService"
       FROM public."Hospital" h WHERE h."userId" = $1`,
      [hospitalId],
    );
    if (hospital.rows.length === 0) {
      throw {
        status: 400,
        message: "Ambulances are only available for Hospital organizations",
        code: "NOT_HOSPITAL",
      };
    }

    const result = await pool.query(
      `INSERT INTO public."Ambulance" ("hospitalId", "plateNumber", "status")
       VALUES ($1, $2, $3)
       RETURNING *`,
      [hospitalId, input.plateNumber, input.status || "Available"],
    );
    return result.rows[0];
  }

  static async updateAmbulanceStatus(
    hospitalId: string,
    ambulanceId: number,
    status: "Available" | "OnTrip" | "Maintenance",
  ) {
    const result = await pool.query(
      `UPDATE public."Ambulance"
       SET "status" = $1
       WHERE "ambulanceId" = $2 AND "hospitalId" = $3
       RETURNING *`,
      [status, ambulanceId, hospitalId],
    );
    return result.rows[0] || null;
  }

}
