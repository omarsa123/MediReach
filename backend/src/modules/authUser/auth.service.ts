import bcrypt from "bcrypt";
import jwt from "jsonwebtoken";
import { UserModel } from "../../modules/user/user.model.js";
import {
  isUniqueViolation,
  mapUniqueViolationMessage,
  toPublicUser,
} from "../../utils/response.utils.js";
import { EmailService } from "../../services/email.service.js";
import { StorageService } from "../../services/storage.service.js";
import { OtpService } from "./otp.service.js";
import { pool } from "../../config/dbconfig.js";
import { supabaseAdmin } from "../../config/subabase.js";
import {
  GoogleAuthService,
  generateLocalTokens,
} from "./google-auth.service.js";

export { generateLocalTokens };

const getJwtSecret = (): string => {
  const secret = process.env.JWT_SECRET;
  if (!secret) {
    throw new Error(
      "FATAL ERROR: JWT_SECRET is missing in environment variables.",
    );
  }
  return secret;
};

function normalizeEmail(email: string): string {
  return email.trim().toLowerCase();
}

function normalizeStatus(status: unknown): string {
  return (status ?? "").toString().trim().toLowerCase();
}

function isLoginAllowed(status: string): boolean {
  return status === "active";
}

function isAwaitingApproval(status: string, role?: string): boolean {
  if (role === "provider" || role === "organization") {
    return status === "inactive" || status === "pending";
  }
  return false;
}

function isUnverified(status: string): boolean {
  return (
    status === "inactive" || status === "unverified" || status === "pending"
  );
}

export class AuthService {
  static async register(
    body: any,
    options?: { skipEmailVerification?: boolean },
  ) {
    body.email = normalizeEmail(String(body.email || ""));
    let role = body.role || "patient";
    if (role === "doctor") role = "provider";
    if (role === "organizer") role = "organization";

    if (!["patient", "provider", "organization"].includes(role)) {
      throw {
        status: 400,
        message: "Unsupported registration role",
        code: "INVALID_ROLE",
      };
    }
    if (!body.name || typeof body.name !== "string" || !body.name.trim()) {
      throw { status: 400, message: "name is required", code: "NAME_REQUIRED" };
    }
    if (!body.email || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(body.email)) {
      throw {
        status: 400,
        message: "A valid email is required",
        code: "INVALID_EMAIL",
      };
    }
    if (!body.phone || typeof body.phone !== "string" || !body.phone.trim()) {
      throw {
        status: 400,
        message: "phone is required",
        code: "PHONE_REQUIRED",
      };
    }
    if (role === "provider" && !body.licenseNumber) {
      throw {
        status: 400,
        message: "licenseNumber is required for provider registration",
        code: "LICENSE_REQUIRED",
      };
    }
    if (
      role === "organization" &&
      !body.licenseDocumentUrl &&
      !body.licenseDocumentBase64
    ) {
      throw {
        status: 400,
        message:
          "licenseDocumentUrl or licenseDocumentBase64 is required for organization registration",
        code: "LICENSE_DOCUMENT_REQUIRED",
      };
    }

    let username = body.username;
    if (!username || typeof username !== "string" || username.trim() === "") {
      const base = (body.name || body.email?.split("@")[0] || "user")
        .toLowerCase()
        .replace(/[^a-z0-9_]/g, "");
      username = `${base}_${Math.floor(1000 + Math.random() * 9000)}`;
    }

    if (await UserModel.isEmailTaken(body.email)) {
      throw {
        status: 409,
        message: "This email is already registered",
        code: "EMAIL_EXISTS",
      };
    }

    if (body.phone && (await UserModel.isPhoneTaken(body.phone))) {
      throw {
        status: 409,
        message: "This phone number is already registered",
        code: "PHONE_EXISTS",
      };
    }

    if (!body.password || String(body.password).length < 6) {
      throw {
        status: 400,
        message: "Password must be at least 6 characters",
        code: "WEAK_PASSWORD",
      };
    }

    const isProvider = role === "provider";
    if (isProvider && !body.profileImageBase64) {
      throw {
        status: 400,
        message: "A profile photo is required for provider accounts",
        code: "PROFILE_IMAGE_REQUIRED",
      };
    }

    const { data, error } = await supabaseAdmin.auth.admin.createUser({
      email: body.email,
      password: body.password,
      email_confirm: false,
      user_metadata: {
        name: body.name,
        username,
        phone: body.phone,
        role,
      },
    });

    if (error || !data?.user) {
      console.error("[Register] Supabase Auth error:", error);
      if (
        error?.code === "email_exists" ||
        error?.code === "user_already_exists"
      ) {
        throw {
          status: 409,
          message: "An authentication account already exists for this email.",
          code: "AUTH_EMAIL_EXISTS",
        };
      }
      throw {
        status: 502,
        message: error?.message || "Failed to create authentication account",
        code: "AUTH_CREATE_FAILED",
      };
    }

    const userId = data.user.id;

    let profilePictureUrl: string | null = null;
    let licenseDocumentUrl: string | null = body.licenseDocumentUrl || null;
    try {
      // استخدام StorageService الموحد بدلاً من الكود المكرر
      if (body.profileImageBase64) {
        profilePictureUrl = await StorageService.uploadProfileImage(
          body.profileImageBase64,
          userId,
        );
      }
      if (
        role === "organization" &&
        !licenseDocumentUrl &&
        body.licenseDocumentBase64
      ) {
        licenseDocumentUrl = await StorageService.uploadOrganizationLicense(
          body.licenseDocumentBase64,
          userId,
        );
      }
    } catch (imageError) {
      try {
        await supabaseAdmin.auth.admin.deleteUser(userId);
      } catch (_) {}
      throw imageError;
    }

    const passwordHash = await bcrypt.hash(body.password, 10);

    const {
      profileImageBase64: _img,
      licenseDocumentBase64: _lic,
      password: _pw,
      ...safeBody
    } = body;

    let publicUser;
    try {
      publicUser = await UserModel.createFromAuth(
        userId,
        {
          ...safeBody,
          role,
          username,
          profilePictureUrl,
          licenseDocumentUrl,
        },
        passwordHash,
      );
    } catch (dbError) {
      try {
        await supabaseAdmin.auth.admin.deleteUser(userId);
      } catch (_) {}
      if (isUniqueViolation(dbError)) {
        throw {
          status: 409,
          message: mapUniqueViolationMessage(dbError),
          code: "UNIQUE_VIOLATION",
        };
      }
      throw dbError;
    }

    if (!options?.skipEmailVerification) {
      const otp = await OtpService.issue("verify", body.email);
      try {
        await EmailService.sendVerificationEmail(body.email, otp);
      } catch (emailErr: any) {
        console.error(
          "[Register] Failed to send verification email:",
          emailErr?.message,
        );
      }
    }

    return {
      user: toPublicUser(publicUser),
      needsVerification: !options?.skipEmailVerification,
      email: body.email,
    };
  }

  static async login(body: { email: string; password: string }) {
    const email = normalizeEmail(body.email);
    const localUser = await UserModel.findByEmail(email);
    if (!localUser?.passwordHash) {
      throw {
        status: 401,
        message: "Invalid email or password",
        code: "INVALID_CREDENTIALS",
      };
    }

    const isMatch = await bcrypt.compare(body.password, localUser.passwordHash);
    if (!isMatch) {
      throw {
        status: 401,
        message: "Invalid email or password",
        code: "INVALID_CREDENTIALS",
      };
    }

    const publicUser = await UserModel.findById(localUser.userId);
    if (!publicUser) {
      throw {
        status: 401,
        message: "User profile not found",
        code: "PROFILE_MISSING",
      };
    }

    const status = normalizeStatus(publicUser.status);
    const role = (publicUser.role || "").toString().toLowerCase();

    // منع الحسابات الموقوفة أو غير الموثقة من الدخول
    if (["suspended", "banned", "rejected"].includes(status)) {
      throw {
        status: 403,
        message: "Your account has been suspended or rejected.",
        code: "ACCOUNT_SUSPENDED",
      };
    }

    // Email verification must be completed before checking professional approval.
    if (!isLoginAllowed(status) && isUnverified(status)) {
      throw {
        status: 403,
        message: "Please verify your email before signing in.",
        code: "EMAIL_NOT_VERIFIED",
        data: { email: publicUser.email },
      };
    }

    const roles: string[] = Array.isArray((publicUser as any).roles)
      ? (publicUser as any).roles.map((value: unknown) => String(value).toLowerCase())
      : [role];

    // Provider approval is independent from a clinic profile attached to the same User.
    if (roles.includes("provider")) {
      const providerStatus = normalizeStatus(
        (publicUser as any).providerVerificationStatus,
      );
      if (providerStatus !== "approved") {
        throw {
          status: 403,
          message: providerStatus === "rejected"
            ? "Your provider profile was rejected by the administrator."
            : "Your provider profile is awaiting administrator approval.",
          code: providerStatus === "rejected" ? "PROVIDER_REJECTED" : "PROVIDER_PENDING",
        };
      }
    } else if (roles.includes("organization")) {
      const organizationStatus = normalizeStatus(
        (publicUser as any).organizationVerificationStatus,
      );
      if (organizationStatus !== "approved") {
        throw {
          status: 403,
          message: "Your organization is awaiting administrator approval.",
          code: "ORGANIZATION_PENDING",
        };
      }
    } else if (isAwaitingApproval(status, role)) {
      throw {
        status: 403,
        message: "Your account is awaiting administrator approval.",
        code: "ACCOUNT_PENDING",
      };
    }

    if (!isLoginAllowed(status)) {
      if (isUnverified(status)) {
        throw {
          status: 403,
          message: "Please verify your email before signing in.",
          code: "EMAIL_NOT_VERIFIED",
          data: { email: publicUser.email },
        };
      }
      throw {
        status: 403,
        message: `Account is ${status || "inactive"}. Contact support.`,
        code: "ACCOUNT_INACTIVE",
      };
    }

    const tokens = generateLocalTokens(publicUser.userId, publicUser.email);
    return { user: toPublicUser(publicUser), session: tokens };
  }

  static async refreshToken(refreshToken: string) {
    if (!refreshToken) {
      throw {
        status: 400,
        message: "refreshToken is required",
        code: "MISSING_REFRESH_TOKEN",
      };
    }

    const secret = getJwtSecret();
    try {
      const payload: any = jwt.verify(refreshToken, secret);
      if (payload.type !== "refresh") {
        throw {
          status: 401,
          message: "Invalid refresh token type",
          code: "INVALID_REFRESH_TOKEN",
        };
      }
      const user = await UserModel.findById(payload.userId);
      if (!user || !isLoginAllowed(normalizeStatus(user.status))) {
        throw {
          status: 401,
          message: "User not found or inactive",
          code: "USER_INACTIVE",
        };
      }

      const tokens = generateLocalTokens(user.userId, user.email);
      return { user: toPublicUser(user), session: tokens };
    } catch (err: any) {
      if (err.status) throw err;
      throw {
        status: 401,
        message: "Invalid or expired refresh token",
        code: "INVALID_REFRESH_TOKEN",
      };
    }
  }

  static async forgotPassword(email: string) {
    email = normalizeEmail(email || "");
    if (!email) {
      throw {
        status: 400,
        message: "Email is required",
        code: "MISSING_EMAIL",
      };
    }

    const user = await UserModel.findByEmail(email);
    if (user) {
      const otp = await OtpService.issue("reset", email);
      await EmailService.sendPasswordResetEmail(email, otp);
    }
    return true;
  }

  static async verifyResetPasswordOtp(email: string, otp: string) {
    email = normalizeEmail(email || "");
    otp = String(otp || "").trim();
    if (!email || !otp) {
      throw {
        status: 400,
        message: "email and otp are required",
        code: "MISSING_FIELDS",
      };
    }

    const isValid = await OtpService.verify("reset", email, otp, false);
    if (!isValid) {
      throw {
        status: 400,
        message: "Invalid or expired OTP code",
        code: "INVALID_OTP",
      };
    }

    const user = await UserModel.findByEmail(email);
    if (!user) {
      throw { status: 404, message: "User not found", code: "NOT_FOUND" };
    }
    return { verified: true, email };
  }

  static async resetPasswordWithOtp(
    email: string,
    otp: string,
    newPassword: string,
  ) {
    email = normalizeEmail(email || "");
    otp = String(otp || "").trim();
    if (!email || !otp || !newPassword) {
      throw {
        status: 400,
        message: "email, otp and newPassword are required",
        code: "MISSING_FIELDS",
      };
    }

    if (String(newPassword).length < 6) {
      throw {
        status: 400,
        message: "Password must be at least 6 characters",
        code: "WEAK_PASSWORD",
      };
    }

    const isValid = await OtpService.verify("reset", email, otp, false);
    if (!isValid) {
      throw {
        status: 400,
        message: "Invalid or expired OTP code",
        code: "INVALID_OTP",
      };
    }

    const user = await UserModel.findByEmail(email);
    if (!user) {
      throw { status: 404, message: "User not found", code: "NOT_FOUND" };
    }

    const { error: authPasswordError } =
      await supabaseAdmin.auth.admin.updateUserById(user.userId, {
        password: newPassword,
      });
    if (authPasswordError) {
      throw {
        status: 502,
        message: authPasswordError.message,
        code: "AUTH_PASSWORD_UPDATE_FAILED",
      };
    }

    const passwordHash = await bcrypt.hash(newPassword, 10);
    const updated = await UserModel.updatePasswordHash(
      user.userId,
      passwordHash,
    );
    if (!updated) {
      throw {
        status: 500,
        message: "Failed to update local password",
        code: "UPDATE_FAILED",
      };
    }

    await OtpService.clear(`reset_${email}`);
    return true;
  }

  static async verifyEmailOtp(email: string, otp: string) {
    email = normalizeEmail(email || "");
    otp = String(otp || "").trim();
    if (!email || !otp) {
      throw {
        status: 400,
        message: "email and otp are required",
        code: "MISSING_FIELDS",
      };
    }

    const isValid = await OtpService.verify("verify", email, otp, false);
    if (!isValid) {
      throw {
        status: 400,
        message: "Invalid or expired verification code",
        code: "INVALID_OTP",
      };
    }

    const user = await UserModel.findByEmail(email);
    if (!user) {
      throw { status: 404, message: "User not found", code: "NOT_FOUND" };
    }

    const { error: confirmError } =
      await supabaseAdmin.auth.admin.updateUserById(user.userId, {
        email_confirm: true,
      });

    if (confirmError) {
      throw {
        status: 502,
        message: "Failed to confirm email with authentication service",
        code: "AUTH_EMAIL_CONFIRM_FAILED",
      };
    }

    const fullUser = await UserModel.findById(user.userId);
    const role = (fullUser?.role || "patient").toString().toLowerCase();

    if (role === "patient" || !fullUser?.role) {
      const client = await pool.connect();
      try {
        await client.query(
          `UPDATE public."User" SET "status" = 'Active' WHERE "userId" = $1`,
          [user.userId],
        );
      } finally {
        client.release();
      }
    }

    await OtpService.clear(`verify_${email}`);

    const updatedUser = await UserModel.findById(user.userId);
    const tokens = generateLocalTokens(updatedUser.userId, updatedUser.email);

    return {
      user: toPublicUser(updatedUser),
      session: tokens,
      verified: true,
    };
  }

  static async resendVerification(email: string) {
    email = normalizeEmail(email || "");
    if (!email) {
      throw {
        status: 400,
        message: "Email is required",
        code: "MISSING_EMAIL",
      };
    }

    const user = await UserModel.findByEmail(email);
    if (!user) return true;

    if (
      normalizeStatus(user.status) === "active" ||
      !(await OtpService.hasPendingVerification(email))
    ) {
      return { message: "This email is already verified." };
    }

    const otp = await OtpService.issue("verify", email);
    await EmailService.sendVerificationEmail(email, otp);
    return true;
  }

  static async getGoogleAuthUrl(expectedRole: string = "patient") {
    return GoogleAuthService.getGoogleAuthUrl(expectedRole);
  }

  static async exchangeGoogleCode(code: string) {
    return GoogleAuthService.exchangeGoogleCode(code);
  }

  static async googleCallback(
    accessToken: string,
    _refreshToken: string,
    expectedRole: string = "patient",
    code?: string,
  ) {
    return GoogleAuthService.googleCallback(
      accessToken,
      _refreshToken,
      expectedRole,
      code,
    );
  }

  // تم تعديل الحذف ليكون آمناً عبر Transactions وعدم تجاهل الأخطاء
  static async hardDeleteUser(email: string) {
    email = normalizeEmail(email || "");
    if (!email) {
      throw {
        status: 400,
        message: "Email is required for deletion",
        code: "MISSING_EMAIL",
      };
    }

    const localUser = await UserModel.findByEmail(email);
    const client = await pool.connect();

    try {
      if (localUser) {
        const uid = localUser.userId;
        await client.query("BEGIN");

        const targetAppointmentsSubquery = `
          SELECT a."appointmentId"
          FROM public."Appointment" a
          LEFT JOIN public."ProviderService" ps ON ps."providerServiceId" = a."providerServiceId"
          LEFT JOIN public."ProviderAssignment" pa ON pa."assignmentId" = ps."assignmentId"
          WHERE a."patientId" = $1
             OR pa."providerId" = $1
             OR pa."organizerId" = $1
        `;

        await client.query(
          `DELETE FROM public."Rate" WHERE "patientId" = $1 OR "providerId" = $1 OR "appointmentId" IN (${targetAppointmentsSubquery})`,
          [uid],
        );
        await client.query(
          `DELETE FROM public."Prescription" WHERE "patientId" = $1 OR "providerId" = $1 OR "appointmentId" IN (${targetAppointmentsSubquery})`,
          [uid],
        );
        await client.query(
          `DELETE FROM public."MedicalNote" WHERE "patientId" = $1 OR "providerId" = $1 OR "appointmentId" IN (${targetAppointmentsSubquery})`,
          [uid],
        );
        await client.query(
          `DELETE FROM public."Appointment" WHERE "appointmentId" IN (${targetAppointmentsSubquery})`,
          [uid],
        );
        await client.query(
          `DELETE FROM public."Schedule" WHERE "assignmentId" IN (SELECT "assignmentId" FROM public."ProviderAssignment" WHERE "providerId" = $1 OR "organizerId" = $1)`,
          [uid],
        );
        await client.query(
          `DELETE FROM public."ProviderService" WHERE "assignmentId" IN (SELECT "assignmentId" FROM public."ProviderAssignment" WHERE "providerId" = $1 OR "organizerId" = $1)`,
          [uid],
        );
        await client.query(
          `DELETE FROM public."ProviderAssignment" WHERE "providerId" = $1 OR "organizerId" = $1`,
          [uid],
        );

        await client.query(`DELETE FROM public."Patient" WHERE "userId" = $1`, [
          uid,
        ]);
        await client.query(
          `DELETE FROM public."Provider" WHERE "userId" = $1`,
          [uid],
        );
        await client.query(
          `DELETE FROM public."Organization" WHERE "userId" = $1`,
          [uid],
        );
        await client.query(`DELETE FROM public."Admin" WHERE "userId" = $1`, [
          uid,
        ]);
        await client.query(`DELETE FROM public."User" WHERE "userId" = $1`, [
          uid,
        ]);

        await client.query("COMMIT");

        // بعد نجاح الحذف المحلي، يتم الحذف من Supabase Auth
        try {
          await supabaseAdmin.auth.admin.deleteUser(uid);
        } catch (supErr) {
          console.error(
            "[HardDelete] Warning: Failed to delete user from Supabase Auth:",
            supErr,
          );
        }
      }
    } catch (dbErr) {
      await client.query("ROLLBACK");
      throw {
        status: 500,
        message: "Failed to delete local user data safely",
        code: "DELETE_FAILED",
      };
    } finally {
      client.release();
    }

    await OtpService.clear(`verify_${email}`);
    await OtpService.clear(`reset_${email}`);
    return { email, deleted: true };
  }
  static async completeGoogleRegistration(body: any) {
    return GoogleAuthService.completeGoogleRegistration(body);
  }
}
