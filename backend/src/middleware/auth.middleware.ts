import type { Request, Response, NextFunction } from "express";
import jwt from "jsonwebtoken";
import { UserModel } from "../modules/user/user.model.js";
import { catchAsync } from "../utils/catchAsync.js";
import { errorResponse } from "../utils/response.utils.js";

// توسيع واجهة الـ Request في TypeScript عشان يقبل user و accessToken بدون أخطاء
declare global {
  namespace Express {
    interface Request {
      user?: any;
      accessToken?: string;
    }
  }
}

export const requireAuth = catchAsync(
  async (req: Request, res: Response, next: NextFunction): Promise<void> => {
    // 1. استخراج التوكن من الهيدر (Authorization: Bearer <token>)
    const authHeader = req.headers.authorization;
    if (!authHeader || !authHeader.startsWith("Bearer ")) {
      res.status(401).json({
        success: false,
        error: "Access denied. No token provided.",
        code: "UNAUTHORIZED",
      });
      return;
    }

    const token = authHeader.split(" ")[1];

    try {
      // 2. فك تشفير التوكن والتحقق من صلاحيته
      const secret = process.env.JWT_SECRET;
      if (!secret) {
        res.status(500).json({
          success: false,
          error: "Server authentication configuration error.",
          code: "AUTH_CONFIG_ERROR",
        });
        return;
      }

      let decoded: { userId: string; type?: string };
      try {
        decoded = jwt.verify(token, secret) as {
          userId: string;
          type?: string;
        };

        // منع استخدام الـ Refresh Token في المسارات المحمية العادية
        if (decoded.type === "refresh") {
          res.status(401).json({
            success: false,
            error: "Cannot use a refresh token as an access token.",
            code: "INVALID_TOKEN_TYPE",
          });
          return;
        }
      } catch {
        res.status(401).json({
          success: false,
          error: "Invalid or expired token.",
          code: "INVALID_TOKEN",
        });
        return;
      }

      // 3. التأكد إن المستخدم لسه موجود وحسابه نشط (Active) في قاعدة البيانات
      const user = await UserModel.findById(decoded.userId);
      const status = (user?.status ?? "").toString().toLowerCase();
      if (!user || status !== "active") {
        res.status(401).json({
          success: false,
          error: "User no longer exists or account is inactive.",
          code: "USER_INACTIVE",
        });
        return;
      }

      // 4. حفظ بيانات المستخدم والتوكن جوه الـ req عشان الكنترولر يستخدمها
      req.user = user;
      req.accessToken = token;

      next();
    } catch (error) {
      next(error);
    }
  },
);
export const authorizeRoles = (...allowedRoles: string[]) => {
  return async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    const authUser = (req as any).user;

    if (!authUser || !authUser.userId) {
      res.status(401).json(errorResponse("Not authenticated", "UNAUTHORIZED"));
      return;
    }

    const freshUser = authUser.roles
      ? authUser
      : await UserModel.findById(authUser.userId);
    const userRoles: string[] = Array.isArray(freshUser?.roles)
      ? freshUser.roles.map((value: unknown) => String(value))
      : freshUser?.role
        ? [String(freshUser.role)]
        : [];
    const matchedRole = allowedRoles.find((allowedRole) =>
      userRoles.includes(allowedRole),
    );

    if (!matchedRole) {
      res
        .status(403)
        .json(
          errorResponse(
            `Access denied. Required role: ${allowedRoles.join(" or ")}`,
            "FORBIDDEN",
          ),
        );
      return;
    }

    // Preserve the legacy primary role and expose the role matched by this route.
    (req as any).user.roles = userRoles;
    (req as any).user.activeRole = matchedRole;
    next();
  };
};
