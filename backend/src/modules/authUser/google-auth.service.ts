import jwt from "jsonwebtoken";
import { UserModel } from "../../modules/user/user.model.js";
import { toPublicUser } from "../../utils/response.utils.js";
import { pool } from "../../config/dbconfig.js";
import { supabase } from "../../config/subabase.js";
import { ProviderProfileRepository } from "../provider/repositories/provider-profile.repository.js";

const getJwtSecret = (): string => {
  const secret = process.env.JWT_SECRET;
  if (!secret) {
    throw new Error(
      "FATAL ERROR: JWT_SECRET is missing in environment variables.",
    );
  }
  return secret;
};

export const generateLocalTokens = (userId: string, email: string) => {
  const secret = getJwtSecret();
  const accessToken = jwt.sign({ userId, email }, secret, { expiresIn: "1h" });
  const localRefreshToken = jwt.sign(
    { userId, email, type: "refresh" },
    secret,
    { expiresIn: "7d" },
  );

  return {
    accessToken,
    refreshToken: localRefreshToken,
    expiresIn: 3600,
    tokenType: "bearer",
  };
};

function normalizeStatus(status: unknown): string {
  return (status ?? "").toString().trim().toLowerCase();
}

export class GoogleAuthService {
  static async getGoogleAuthUrl(expectedRole: string = "patient") {
    const redirectTo = process.env.APP_OAUTH_REDIRECT_URL || "medreach://auth";
    let callbackUrl: URL;
    try {
      callbackUrl = new URL(redirectTo);
    } catch {
      throw {
        status: 500,
        message: "APP_OAUTH_REDIRECT_URL is invalid",
        code: "OAUTH_REDIRECT_INVALID",
      };
    }

    const { data, error } = await supabase.auth.signInWithOAuth({
      provider: "google",
      options: {
        redirectTo: callbackUrl.toString(),
        skipBrowserRedirect: true,
      },
    });

    if (error || !data?.url) {
      throw {
        status: 400,
        message: error?.message || "Failed to generate Google auth URL",
        code: "GOOGLE_URL_ERROR",
      };
    }
    return { url: data.url };
  }

  static async exchangeGoogleCode(code: string) {
    if (!code) {
      throw {
        status: 400,
        message: "Google authorization code is missing",
        code: "GOOGLE_CODE_MISSING",
      };
    }

    const { data, error } = await supabase.auth.exchangeCodeForSession(code);
    if (error || !data.session?.access_token || !data.session.refresh_token) {
      throw {
        status: 401,
        message:
          error?.message || "Could not exchange Google authorization code",
        code: "GOOGLE_CODE_EXCHANGE_FAILED",
      };
    }

    return {
      accessToken: data.session.access_token,
      refreshToken: data.session.refresh_token,
    };
  }

  static async googleCallback(
    accessToken: string,
    _refreshToken: string,
    _expectedRole: string = "patient",
    code?: string,
  ) {
    let resolvedAccessToken = accessToken;

    if (
      (!resolvedAccessToken || resolvedAccessToken.trim() === "") &&
      code &&
      code.trim() !== ""
    ) {
      const exchanged = await this.exchangeGoogleCode(code);
      resolvedAccessToken = exchanged.accessToken;
    }

    if (!resolvedAccessToken) {
      throw {
        status: 400,
        message: "accessToken or code is required",
        code: "MISSING_TOKENS",
      };
    }

    const { data: userData, error: userError } =
      await supabase.auth.getUser(resolvedAccessToken);
    if (userError || !userData.user) {
      throw {
        status: 401,
        message: "Invalid Google tokens or code",
        code: "INVALID_TOKENS",
      };
    }

    const supabaseUser = userData.user;
    const isGoogleIdentity =
      supabaseUser.app_metadata?.provider === "google" ||
      (supabaseUser.identities || []).some(
        (identity) => identity.provider === "google",
      );
    if (!isGoogleIdentity) {
      throw {
        status: 403,
        message: "This authentication flow only accepts Google accounts.",
        code: "GOOGLE_IDENTITY_REQUIRED",
      };
    }

    const email = (supabaseUser.email || "").trim().toLowerCase();
    if (!email || !supabaseUser.email_confirmed_at) {
      throw {
        status: 403,
        message: "A verified Google email is required.",
        code: "GOOGLE_EMAIL_NOT_VERIFIED",
      };
    }

    let user = await UserModel.findById(supabaseUser.id);

    if (!user) {
      const byEmail = await UserModel.findByEmail(email);
      if (byEmail) user = await UserModel.findById(byEmail.userId);
    }

    if (!user) {
      const meta = supabaseUser.user_metadata ?? {};
      const name =
        meta.full_name || meta.name || email.split("@")[0] || "Google User";
      const registrationToken = jwt.sign(
        {
          purpose: "google_registration",
          supabaseUserId: supabaseUser.id,
          email,
          name,
        },
        getJwtSecret(),
        { expiresIn: "10m" },
      );

      return {
        isNewUser: true,
        requiresRegistration: true,
        registrationToken,
        googleUser: { email, name },
      };
    }

    const roles: string[] = Array.isArray(user.roles)
      ? user.roles.map((value: unknown) => String(value).toLowerCase())
      : [String(user.role || "patient").toLowerCase()];
    const role = String(user.role || roles[0] || "patient").toLowerCase();
    const currentStatus = normalizeStatus(user.status);

    if (["suspended", "banned", "rejected"].includes(currentStatus)) {
      throw {
        status: 403,
        message: "Your account has been suspended. Please contact support.",
        code: "ACCOUNT_SUSPENDED",
      };
    }

    if (roles.includes("provider")) {
      const providerProfile = await ProviderProfileRepository.findProviderProfile(
        user.userId,
      );
      const verificationStatus = normalizeStatus(
        providerProfile?.verificationStatus || user.providerVerificationStatus || currentStatus,
      );

      if (verificationStatus === "pending" || currentStatus === "pending") {
        throw {
          status: 403,
          message: "Your account is pending admin approval.",
          code: "PROVIDER_PENDING",
        };
      }

      if (
        ["rejected", "suspended", "inactive"].includes(verificationStatus) ||
        ["rejected", "suspended", "inactive"].includes(currentStatus)
      ) {
        throw {
          status: 403,
          message: `Access denied. Your account status is ${verificationStatus || currentStatus}.`,
          code: "PROVIDER_ACCESS_DENIED",
        };
      }
    } else if (roles.includes("organization")) {
      const organizationStatus = normalizeStatus(
        user.organizationVerificationStatus || currentStatus,
      );
      if (organizationStatus !== "approved" || currentStatus !== "active") {
        throw {
          status: 403,
          message: "Your organization is pending admin approval.",
          code: "ORGANIZATION_PENDING",
        };
      }
    } else if (currentStatus !== "active") {
      throw {
        status: 403,
        message:
          "Account is inactive. Please verify your email or contact support.",
        code: "ACCOUNT_INACTIVE",
      };
    }

    const tokens = generateLocalTokens(user.userId, user.email);
    return { user: toPublicUser(user), session: tokens };
  }

  static async completeGoogleRegistration(body: {
    registrationToken: string;
    phone: string;
    name?: string;
    role?: string;
  }) {
    if (!body.registrationToken || !body.phone) {
      throw {
        status: 400,
        message: "registrationToken and phone are required",
        code: "MISSING_FIELDS",
      };
    }

    let decoded: any;
    try {
      decoded = jwt.verify(body.registrationToken, getJwtSecret());
      if (decoded.purpose !== "google_registration") {
        throw new Error("Invalid token purpose");
      }
    } catch {
      throw {
        status: 401,
        message: "Invalid or expired registration token",
        code: "INVALID_REGISTRATION_TOKEN",
      };
    }

    const email = decoded.email;
    const userId = decoded.supabaseUserId;
    const name = body.name?.trim() || decoded.name;
    const phone = body.phone.trim();
    const role = (body.role || "patient").toLowerCase();

    if (await UserModel.isEmailTaken(email)) {
      throw {
        status: 409,
        message: "Email already registered",
        code: "EMAIL_EXISTS",
      };
    }
    if (await UserModel.isPhoneTaken(phone)) {
      throw {
        status: 409,
        message: "Phone already registered",
        code: "PHONE_EXISTS",
      };
    }

    const baseUsername =
      name.toLowerCase().replace(/[^a-z0-9_]/g, "") || "user";
    const username = `${baseUsername}_${Math.floor(1000 + Math.random() * 9000)}`;

    const newUser = await UserModel.createFromAuth(
      userId,
      {
        email,
        name,
        phone,
        username,
        role: (role || "patient") as any,
      },
      undefined as any,
    );

    if (role === "patient") {
      await pool.query(
        `UPDATE public."User" SET "status" = 'Active' WHERE "userId" = $1`,
        [userId],
      );
      const updatedUser = await UserModel.findById(userId);
      const tokens = generateLocalTokens(updatedUser.userId, updatedUser.email);
      return { user: toPublicUser(updatedUser), session: tokens };
    }

    return {
      user: toPublicUser(newUser),
      message: "Registration completed. Awaiting admin approval.",
    };
  }
}
