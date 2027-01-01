import { pool } from "../../config/dbconfig.js";
import bcrypt from "bcrypt";
import { StorageService } from "../../services/storage.service.js";

function normalizeDatabaseGender(value?: string): string | null {
  if (value === undefined || value === null || value === "") return null;
  const key = String(value).trim().toLowerCase().replace(/[ _-]/g, "");
  const map: Record<string, string> = {
    female: "Female",
    male: "Male",
    other: "Other",
    prefernottosay: "PreferNotToSay",
  };
  const normalized = map[key];
  if (!normalized) {
    throw {
      status: 400,
      message: "gender must be Female, Male, Other, or PreferNotToSay",
      code: "INVALID_GENDER",
    };
  }
  return normalized;
}

function normalizeDatabaseBloodType(value?: string): string {
  const raw = String(value || "Unknown").trim();
  const aliases: Record<string, string> = {
    "A+": "A_Positive", "A-": "A_Negative",
    "B+": "B_Positive", "B-": "B_Negative",
    "AB+": "AB_Positive", "AB-": "AB_Negative",
    "O+": "O_Positive", "O-": "O_Negative",
  };
  const normalized = aliases[raw.toUpperCase()] || raw;
  const allowed = new Set([
    "A_Positive", "A_Negative", "B_Positive", "B_Negative",
    "AB_Positive", "AB_Negative", "O_Positive", "O_Negative", "Unknown",
  ]);
  if (!allowed.has(normalized)) {
    throw {
      status: 400,
      message: "bloodType must be one of A+, A-, B+, B-, AB+, AB-, O+, O-, Unknown",
      code: "INVALID_BLOOD_TYPE",
    };
  }
  return normalized;
}

export type UserRole = "patient" | "provider" | "organization" | "admin";

export interface RegisterInput {
  name: string;
  username: string;
  email: string;
  password?: string;
  phone: string;
  address?: string;
  role: UserRole;
  profilePictureUrl?: string | null;

  // Patient
  birthDate?: string;
  gender?: string;
  bloodType?: string;
  allergies?: string;
  medicalHistory?: string;

  // Provider
  providerType?: string;
  specialization?: string;
  licenseNumber?: string;
  qualification?: string;
  experienceYears?: number;

  // Organization
  organizationName?: string;
  organizerType?: "Clinic" | "Hospital" | "Lab" | "PhysiotherapyCenter";
  licenseDocumentUrl?: string;
  description?: string;
  latitude?: number;
  longitude?: number;
  logoUrl?: string;
}

export interface UpdateProfileInput {
  name?: string;
  username?: string;
  phone?: string;
  address?: string;
  profilePictureUrl?: string | null;
}

export class UserModel {
  static async createFromAuth(
    userId: string,
    data: RegisterInput & { profileImageBase64?: string },
    explicitPasswordHash?: string,
  ) {
    // Prefer an already-uploaded URL; only upload from base64 if none was provided
    let profilePictureUrl = data.profilePictureUrl || null;
    if (!profilePictureUrl && data.profileImageBase64) {
      profilePictureUrl = await StorageService.uploadProfileImage(
        data.profileImageBase64,
        userId,
      );
    }

    if (data.role === "organization" && !data.licenseDocumentUrl?.trim()) {
      throw {
        status: 400,
        message: "licenseDocumentUrl is required for organization registration",
        code: "LICENSE_DOCUMENT_REQUIRED",
      };
    }

    if (data.role === "provider" && !profilePictureUrl) {
      profilePictureUrl =
        process.env.DEFAULT_PROVIDER_AVATAR_URL ||
        process.env.DEFAULT_PATIENT_AVATAR_URL ||
        null;
    }
    if (data.role === "provider" && !profilePictureUrl) {
      throw {
        status: 400,
        message: "A provider profile image URL is required by the current database schema",
        code: "PROVIDER_PROFILE_IMAGE_REQUIRED",
      };
    }

    const client = await pool.connect();
    try {
      await client.query("BEGIN");

      const passwordHash = explicitPasswordHash
        ? explicitPasswordHash
        : data.password
          ? await bcrypt.hash(data.password, 10)
          : await bcrypt.hash("OAUTH_USER_DEFAULT_PASS", 10);

      const initialStatus = "Inactive";

      const insertUser = await client.query(
        `INSERT INTO public."User"
          ("userId", "name", "username", "email", "passwordHash", "phone", "address", "status", "profilePictureUrl")
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)
         RETURNING
           "userId", "name", "username", "email", "phone",
           "address", "profilePictureUrl", "createdAt", "status"`,
        [
          userId,
          data.name,
          data.username,
          data.email,
          passwordHash,
          data.phone,
          data.address ?? null,
          initialStatus,
          profilePictureUrl, // <-- تم التعديل هنا لاستخدام الرابط الجديد بعد الرفع
        ],
      );

      const user = insertUser.rows[0];

      // إنشاء الصف في الجدول الفرعي حسب الـ Role
      await this.createRoleRow(client, userId, {
        ...data,
        profilePictureUrl, // تمرير الرابط للجدول الفرعي أيضاً لو محتاجه
      });

      await client.query("COMMIT");
      return { ...user, role: data.role ?? "patient" };
    } catch (error) {
      await client.query("ROLLBACK");
      throw error;
    } finally {
      client.release();
    }
  }

  private static async createRoleRow(
    client: any,
    userId: string,
    data: RegisterInput,
  ) {
    const role = data.role ?? "patient";
    switch (role) {
      case "patient":
        await client.query(
          `INSERT INTO public."Patient"
            ("userId", "bloodType", "birthDate", "gender", "allergies", "medicalHistory")
           VALUES ($1, $2, $3, $4, $5, $6)
           ON CONFLICT ("userId") DO NOTHING`,
          [
            userId,
            normalizeDatabaseBloodType(data.bloodType),
            data.birthDate || null,
            normalizeDatabaseGender(data.gender),
            data.allergies || null,
            data.medicalHistory || null,
          ],
        );
        break;

      case "provider": {
        const providerType = data.providerType || "Doctor";
        const experienceYears = Number(data.experienceYears ?? 0);
        if (!Number.isInteger(experienceYears) || experienceYears < 0 || experienceYears > 32767) {
          throw { status: 400, message: "experienceYears must be an integer from 0 to 32767", code: "INVALID_EXPERIENCE_YEARS" };
        }
        if (!["Doctor", "Nurse", "Physiotherapist", "LabSpecialist"].includes(providerType)) {
          throw { status: 400, message: "Invalid providerType", code: "INVALID_PROVIDER_TYPE" };
        }
        await client.query(
          `INSERT INTO public."Provider"
            ("userId", "providerType", "specialization", "licenseNumber",
             "qualification", "experienceYears", "verificationStatus", "profilePictureUrl")
           VALUES ($1, $2, $3, $4, $5, $6, 'Pending', $7)
           ON CONFLICT ("userId") DO NOTHING`,
          [
            userId,
            providerType,
            data.specialization || "Other",
            data.licenseNumber || `TEMP-${userId.slice(0, 8)}`,
            data.qualification || null,
            data.experienceYears ?? 0,
            data.profilePictureUrl ?? null,
          ],
        );
        break;
      }

      case "organization": {
        const organizerType = data.organizerType || "Clinic";
        if (!["Clinic", "Hospital", "Lab", "PhysiotherapyCenter"].includes(organizerType)) {
          throw { status: 400, message: "Invalid organizerType", code: "INVALID_ORGANIZER_TYPE" };
        }
        await client.query(
          `INSERT INTO public."Organization"
            ("userId", "organizationName", "organizerType", "address",
             "verificationStatus", "licenseDocumentUrl", "description",
             "latitude", "longitude", "logoUrl")
           VALUES ($1, $2, $3, $4, 'Pending', $5, $6, $7, $8, $9)
           ON CONFLICT ("userId") DO NOTHING`,
          [
            userId,
            data.organizationName || "Pending Name",
            organizerType,
            data.address || "Pending Address",
            data.licenseDocumentUrl || null,
            data.description || null,
            data.latitude ?? null,
            data.longitude ?? null,
            data.logoUrl ?? null,
          ],
        );

        // The fixed schema models organization subtypes in separate tables.
        switch (organizerType) {
          case "Clinic":
            await client.query(
              `INSERT INTO public."Clinic" ("userId", "specialization") VALUES ($1, $2)`,
              [userId, data.specialization || "Other"],
            );
            break;
          case "Hospital":
            await client.query(
              `INSERT INTO public."Hospital" ("userId") VALUES ($1)`,
              [userId],
            );
            break;
          case "Lab":
            await client.query(
              `INSERT INTO public."Lab" ("userId") VALUES ($1)`,
              [userId],
            );
            break;
          case "PhysiotherapyCenter":
            await client.query(
              `INSERT INTO public."PhysiotherapyCenter" ("userId") VALUES ($1)`,
              [userId],
            );
            break;
        }
        break;
      }

      case "admin":
        await client.query(
          `INSERT INTO public."Admin" ("userId")
           VALUES ($1)
           ON CONFLICT ("userId") DO NOTHING`,
          [userId],
        );
        break;

      default:
        await client.query(
          `INSERT INTO public."Patient" ("userId", "bloodType")
           VALUES ($1, 'Unknown')
           ON CONFLICT ("userId") DO NOTHING`,
          [userId],
        );
    }
  }

  static async findById(userId: string) {
    const result = await pool.query(
      `SELECT
         u."userId", u."name", u."username", u."email", u."phone",
         u."address", u."profilePictureUrl", u."createdAt", u."status",
         CASE
           WHEN a."userId" IS NOT NULL THEN 'admin'
           WHEN pr."userId" IS NOT NULL THEN 'provider'
           WHEN o."userId"  IS NOT NULL THEN 'organization'
           ELSE 'patient'
         END AS role,
         ARRAY_REMOVE(ARRAY[
           CASE WHEN p."userId" IS NOT NULL THEN 'patient' END,
           CASE WHEN pr."userId" IS NOT NULL THEN 'provider' END,
           CASE WHEN o."userId" IS NOT NULL THEN 'organization' END,
           CASE WHEN a."userId" IS NOT NULL THEN 'admin' END
         ], NULL) AS roles,
         p."bloodType",
         pr."providerType", pr."specialization", pr."licenseNumber",
         pr."verificationStatus" AS "providerVerificationStatus",
         pr."profilePictureUrl" AS "providerProfilePicture",
         o."organizationName", o."organizerType",
         o."verificationStatus" AS "organizationVerificationStatus"
       FROM public."User" u
       LEFT JOIN public."Patient"      p  ON p."userId"  = u."userId"
       LEFT JOIN public."Provider"     pr ON pr."userId" = u."userId"
       LEFT JOIN public."Organization" o  ON o."userId"  = u."userId"
       LEFT JOIN public."Admin"        a  ON a."userId"  = u."userId"
       WHERE u."userId" = $1
       LIMIT 1`,
      [userId],
    );

    if (result.rows.length === 0) return null;
    return result.rows[0];
  }

  static async updateProfile(userId: string, data: UpdateProfileInput) {
    const fields: string[] = [];
    const values: unknown[] = [];
    let idx = 1;

    if (data.name !== undefined) {
      fields.push(`"name" = $${idx++}`);
      values.push(data.name);
    }
    if (data.username !== undefined) {
      fields.push(`"username" = $${idx++}`);
      values.push(data.username);
    }
    if (data.phone !== undefined) {
      fields.push(`"phone" = $${idx++}`);
      values.push(data.phone);
    }
    if (data.address !== undefined) {
      fields.push(`"address" = $${idx++}`);
      values.push(data.address);
    }
    if (data.profilePictureUrl !== undefined) {
      fields.push(`"profilePictureUrl" = $${idx++}`);
      values.push(data.profilePictureUrl);
    }

    if (fields.length === 0) {
      return this.findById(userId);
    }

    values.push(userId);

    const result = await pool.query(
      `UPDATE public."User"
       SET ${fields.join(", ")}
       WHERE "userId" = $${idx}
       RETURNING "userId"`,
      values,
    );

    if (result.rows.length === 0) return null;
    return this.findById(userId);
  }

  static async isUsernameTaken(
    username: string,
    excludeUserId?: string,
  ): Promise<boolean> {
    const query = excludeUserId
      ? `SELECT 1 FROM public."User" WHERE "username" = $1 AND "userId" != $2 LIMIT 1`
      : `SELECT 1 FROM public."User" WHERE "username" = $1 LIMIT 1`;
    const params = excludeUserId ? [username, excludeUserId] : [username];
    const res = await pool.query(query, params);
    return res.rows.length > 0;
  }

  static async isEmailTaken(email: string): Promise<boolean> {
    const res = await pool.query(
      `SELECT 1
       FROM public."User"
       WHERE LOWER(TRIM("email")) = $1
       LIMIT 1`,
      [email.trim().toLowerCase()],
    );
    return res.rows.length > 0;
  }

  static async findByEmail(email: string) {
    const result = await pool.query(
      `SELECT
         "userId", "name", "username", "email", "phone", "passwordHash",
         "address", "profilePictureUrl", "createdAt", "status"
       FROM public."User"
       WHERE LOWER(TRIM("email")) = $1`,
      [email.trim().toLowerCase()],
    );
    if (result.rows.length === 0) return null;
    return result.rows[0];
  }

  static async isPhoneTaken(
    phone: string,
    excludeUserId?: string,
  ): Promise<boolean> {
    const query = excludeUserId
      ? `SELECT 1 FROM public."User" WHERE "phone" = $1 AND "userId" != $2 LIMIT 1`
      : `SELECT 1 FROM public."User" WHERE "phone" = $1 LIMIT 1`;
    const params = excludeUserId ? [phone, excludeUserId] : [phone];
    const res = await pool.query(query, params);
    return res.rows.length > 0;
  }

  static async updatePasswordHash(
    userId: string,
    passwordHash: string,
  ): Promise<boolean> {
    const result = await pool.query(
      `UPDATE public."User"
       SET "passwordHash" = $1
       WHERE "userId" = $2
       RETURNING "userId"`,
      [passwordHash, userId],
    );
    return result.rows.length > 0;
  }

  static async deleteByEmail(email: string): Promise<boolean> {
    const result = await pool.query(
      `DELETE FROM public."User" WHERE "email" = $1 RETURNING "userId"`,
      [email],
    );
    return result.rows.length > 0;
  }
}
