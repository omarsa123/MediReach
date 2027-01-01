import { Router } from "express";
import { VideoController } from "./video.controller.js";
import {
  requireAuth,
  authorizeRoles,
} from "../../middleware/auth.middleware.js";

export const videoRouter = Router();

videoRouter.post(
  "/consent/:appointmentId",
  requireAuth,
  authorizeRoles("patient", "provider"),
  VideoController.recordConsent,
);

/**
 * الطبيب يبدأ التسجيل بعد دخول الطرفين وموافقتهما
 * المريض يستطيع الدخول والانتظار مسبقاً
 */
videoRouter.post(
  "/start/:appointmentId",
  requireAuth,
  authorizeRoles("provider"),
  VideoController.startSession,
);

/**
 * الحصول على توكن LiveKit
 * - المريض: يدخل وينتظر
 * - الطبيب: يحصل على توكن الغرفة؛ بدء التسجيل عبر POST /start
 */
videoRouter.get(
  "/token/:appointmentId",
  requireAuth,
  VideoController.getRoomToken,
);

/**
 * هل بدأ الدكتور الجلسة؟
 */
videoRouter.get(
  "/status/:appointmentId",
  requireAuth,
  VideoController.getSessionStatus,
);

/**
 * Webhook من LiveKit — يتم التحقق من التوقيع والـ raw body داخل controller
 */
videoRouter.post("/webhook/livekit", VideoController.livekitWebhook);

/**
 * تسجيلات الفيديو — للأدمن فقط
 */
videoRouter.get(
  "/recordings",
  requireAuth,
  authorizeRoles("admin"),
  VideoController.listRecordings,
);

videoRouter.get(
  "/recordings/:recordingId",
  requireAuth,
  authorizeRoles("admin"),
  VideoController.getRecording,
);
