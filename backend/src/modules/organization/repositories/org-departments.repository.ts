import { pool } from "../../../config/dbconfig.js";
import type { CreateDepartmentInput } from "../organization.types.js";

export class OrgDepartmentsRepository {
  static async listDepartments(hospitalId: string) {
    const result = await pool.query(
      `SELECT d."departmentId", d."hospitalId", d."name", d."description"
       FROM public."Department" d
       WHERE d."hospitalId" = $1
       ORDER BY d."name" ASC`,
      [hospitalId],
    );
    return result.rows;
  }

  static async createDepartment(
    hospitalId: string,
    input: CreateDepartmentInput,
  ) {
    // Ensure it's a hospital
    const hospital = await pool.query(
      `SELECT h."userId" FROM public."Hospital" h WHERE h."userId" = $1`,
      [hospitalId],
    );
    if (hospital.rows.length === 0) {
      throw {
        status: 400,
        message: "Departments are only available for Hospital organizations",
        code: "NOT_HOSPITAL",
      };
    }

    const result = await pool.query(
      `INSERT INTO public."Department" ("hospitalId", "name", "description")
       VALUES ($1, $2, $3)
       RETURNING *`,
      [hospitalId, input.name, input.description ?? null],
    );
    return result.rows[0];
  }

  static async updateDepartment(
    hospitalId: string,
    departmentId: number,
    data: { name?: string; description?: string | null },
  ) {
    const fields: string[] = [];
    const values: unknown[] = [];
    let idx = 1;
    if (data.name !== undefined) {
      fields.push(`"name" = $${idx++}`);
      values.push(data.name);
    }
    if (data.description !== undefined) {
      fields.push(`"description" = $${idx++}`);
      values.push(data.description);
    }
    if (fields.length === 0) {
      throw { status: 400, message: "No fields to update", code: "NO_FIELDS" };
    }
    values.push(departmentId, hospitalId);
    const result = await pool.query(
      `UPDATE public."Department"
       SET ${fields.join(", ")}
       WHERE "departmentId" = $${idx++} AND "hospitalId" = $${idx}
       RETURNING *`,
      values,
    );
    return result.rows[0] || null;
  }

  static async deleteDepartment(hospitalId: string, departmentId: number) {
    const result = await pool.query(
      `DELETE FROM public."Department"
       WHERE "departmentId" = $1 AND "hospitalId" = $2
       RETURNING *`,
      [departmentId, hospitalId],
    );
    return result.rows[0] || null;
  }

  // ---------- ProviderDepartment ----------
  static async assignProviderToDepartment(
    hospitalId: string,
    assignmentId: number,
    departmentId: number,
  ) {
    // Verify department belongs to hospital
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

    // Verify assignment belongs to this org
    const assignment = await pool.query(
      `SELECT "assignmentId" FROM public."ProviderAssignment"
       WHERE "assignmentId" = $1 AND "organizerId" = $2`,
      [assignmentId, hospitalId],
    );
    if (assignment.rows.length === 0) {
      throw {
        status: 404,
        message: "Assignment not found for this organization",
        code: "ASSIGNMENT_NOT_FOUND",
      };
    }

    const result = await pool.query(
      `INSERT INTO public."ProviderDepartment" ("assignmentId", "departmentId")
       VALUES ($1, $2)
       ON CONFLICT ("assignmentId", "departmentId") DO NOTHING
       RETURNING *`,
      [assignmentId, departmentId],
    );
    if (result.rows.length === 0) {
      throw {
        status: 409,
        message: "Provider already assigned to this department",
        code: "ALREADY_ASSIGNED",
      };
    }
    return result.rows[0];
  }

  static async listDepartmentProviders(
    hospitalId: string,
    departmentId: number,
  ) {
    const result = await pool.query(
      `SELECT
         pd."providerDepartmentId",
         pd."assignmentId",
         pd."departmentId",
         pa."providerId",
         u."name" AS "providerName",
         pr."providerType",
         pr."specialization"
       FROM public."ProviderDepartment" pd
       JOIN public."Department" d ON d."departmentId" = pd."departmentId"
       JOIN public."ProviderAssignment" pa ON pa."assignmentId" = pd."assignmentId"
       JOIN public."Provider" pr ON pr."userId" = pa."providerId"
       JOIN public."User" u ON u."userId" = pr."userId"
       WHERE d."hospitalId" = $1 AND d."departmentId" = $2`,
      [hospitalId, departmentId],
    );
    return result.rows;
  }

}
