import { Request, Response, NextFunction } from "express";
import { VideoService } from "../../services/video.service.js";
import { pool } from "../../config/dbconfig.js";
import { VideoRecordingModel } from "./video.model.js";
import { WebhookReceiver } from "livekit-server-sdk";
import { transitionAppointmentStatus } from "../appointment/appointment.service.js";
import { catchAsync } from "../../utils/catchAsync.js";
import dayjs from "dayjs";
import utc from "dayjs/plugin/utc.js";
import timezone from "dayjs/plugin/timezone.js";

/**
 * VIDEO_PRE_START_MINUTES: الدكتور يقدر يفتح الجلسة قبل الموعد بـ (افتراضي 15)
 * VIDEO_POST_END_MINUTES: الجلسة تفضل متاحة بعد الانتهاء بـ (افتراضي 30)
 */

dayjs.extend(utc);
dayjs.extend(timezone);

// الدالة الجديدة البديلة لـ buildDateTime لضمان توقيت مصر بدقة
function parseAppointmentDateTime(dateVal: any, timeVal: string) {
  let dateStr: string;
  if (dateVal instanceof Date) {
    dateStr = dateVal.toISOString().split("T")[0];
  } else {
    dateStr = String(dateVal).split("T")[0];
  }
  const time = String(timeVal || "00:00:00").slice(0, 8);
  // قراءة الموعد وتفسيره حصرياً بتوقيت القاهرة
  return dayjs.tz(`${dateStr} ${time}`, "YYYY-MM-DD HH:mm:ss", "Africa/Cairo");
}
const VIDEO_PRE_START_MINUTES =
  Number(process.env.VIDEO_PRE_START_MINUTES) || 60;
const VIDEO_POST_END_MINUTES = Number(process.env.VIDEO_POST_END_MINUTES) || 30;

async function loadAppointment(appointmentId: string | number) {
  const result = await pool.query(
    `SELECT a."appointmentId", a."appointmentDate", a."startTime", a."endTime", a."status",
            a."patientId", pa."providerId", ps."deliveryMode", a."sessionStarted", a."sessionStartedAt", a."patientRecordingConsentAt", a."providerRecordingConsentAt"
     FROM public."Appointment" a
     JOIN public."ProviderService" ps ON ps."providerServiceId" = a."providerServiceId"
     JOIN public."ProviderAssignment" pa ON pa."assignmentId" = ps."assignmentId"
     WHERE a."appointmentId" = $1`,
    [appointmentId],
  );
  return result.rows[0] || null;
}

function isWithinVideoWindow(appointment: any): {
  ok: boolean;
  reason?: string;
} {
  const status = String(appointment.status || "");
  if (status !== "Confirmed" && status !== "InProgress") {
    return {
      ok: false,
      reason: `Consultation is not available. Appointment status is: ${status}`,
    };
  }

  // الوقت الحالي بتوقيت مصر حصرياً
  const now = dayjs().tz("Africa/Cairo");

  // استخدام الدالة الجديدة المظبوطة على توقيت القاهرة
  const startDt = parseAppointmentDateTime(
    appointment.appointmentDate,
    appointment.startTime,
  );
  const endDt = parseAppointmentDateTime(
    appointment.appointmentDate,
    appointment.endTime,
  );

  const windowStart = startDt.subtract(VIDEO_PRE_START_MINUTES, "minute");
  const windowEnd = endDt.add(VIDEO_POST_END_MINUTES, "minute");

  if (now.isBefore(windowStart)) {
    return {
      ok: false,
      reason: `Video session opens ${VIDEO_PRE_START_MINUTES} minutes before the appointment`,
    };
  }
  if (now.isAfter(windowEnd)) {
    return {
      ok: false,
      reason: "The video session window has closed",
    };
  }
  return { ok: true };
}

function isRecordingReviewer(user: any): boolean {
  if (user?.role !== "admin" || !user?.userId) return false;
  const allowedIds = (process.env.RECORDING_REVIEW_ADMIN_IDS || "")
    .split(",").map((value) => value.trim()).filter(Boolean);
  return allowedIds.includes(String(user.userId));
}

export class VideoController {
  /** Both participants must explicitly consent before the provider starts recording. */
  static recordConsent = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      const appointment = await loadAppointment(req.params.appointmentId as string);
      if (!appointment) {
        res.status(404).json({ success: false, message: "Appointment not found", code: "NOT_FOUND" });
        return;
      }
      if (String(appointment.deliveryMode || "").toLowerCase() !== "online") {
        res.status(400).json({ success: false, message: "Recording consent applies only to Online services", code: "VIDEO_NOT_AVAILABLE_FOR_DELIVERY_MODE" });
        return;
      }
      const isPatient = appointment.patientId === user.userId;
      const isProvider = appointment.providerId === user.userId;
      if (!isPatient && !isProvider) {
        res.status(403).json({ success: false, message: "Only appointment participants can record consent", code: "FORBIDDEN" });
        return;
      }
      if (req.body?.consent !== true) {
        res.status(400).json({ success: false, message: "Explicit consent=true is required to enter the recorded consultation", code: "RECORDING_CONSENT_REQUIRED" });
        return;
      }
      const column = isPatient ? '"patientRecordingConsentAt"' : '"providerRecordingConsentAt"';
      const result = await pool.query(
        `UPDATE public."Appointment" SET ${column} = NOW() WHERE "appointmentId" = $1 RETURNING "patientRecordingConsentAt", "providerRecordingConsentAt"`,
        [req.params.appointmentId],
      );
      res.json({ success: true, message: "Recording consent saved", data: { patientConsented: Boolean(result.rows[0]?.patientRecordingConsentAt), providerConsented: Boolean(result.rows[0]?.providerRecordingConsentAt) } });
    },
  );

  /**
   * المزود فقط: يبدأ جلسة الفيديو
   * POST /api/v1/video/start/:appointmentId
   */
  static startSession = catchAsync(
    async (req: Request, res: Response, _next: NextFunction): Promise<void> => {
      const { appointmentId } = req.params;
      const userId = (req as any).user?.userId;
      const userRole = (req as any).user?.role;

      if (!userId) {
        res.status(401).json({ success: false, message: "Unauthorized", code: "UNAUTHORIZED" });
        return;
      }

      const client = await pool.connect();
      let transactionOpen = false;
      let startedEgressId: string | null = null;
      const roomName = `medreach-appointment-${appointmentId}`;
      let startedAt: Date | string | null = null;

      try {
        await client.query("BEGIN");
        transactionOpen = true;

        // Lock the appointment row so concurrent start requests cannot create duplicate Egress recordings.
        const appointmentResult = await client.query(
          `SELECT a."appointmentId", a."appointmentDate", a."startTime", a."endTime", a."status",
                  a."patientId", pa."providerId", ps."deliveryMode", a."sessionStarted",
                  a."sessionStartedAt", a."patientRecordingConsentAt", a."providerRecordingConsentAt"
           FROM public."Appointment" a
           JOIN public."ProviderService" ps ON ps."providerServiceId" = a."providerServiceId"
           JOIN public."ProviderAssignment" pa ON pa."assignmentId" = ps."assignmentId"
           WHERE a."appointmentId" = $1
           FOR UPDATE OF a`,
          [appointmentId],
        );
        const appointment = appointmentResult.rows[0];

        if (!appointment) {
          throw { status: 404, message: "Appointment not found", code: "NOT_FOUND" };
        }
        if (appointment.providerId !== userId) {
          throw { status: 403, message: "Only the assigned doctor can start the video session", code: "ONLY_PROVIDER_CAN_START" };
        }
        if (String(appointment.deliveryMode || "").toLowerCase() !== "online") {
          throw { status: 400, message: "Video consultations are available only for Online services", code: "VIDEO_NOT_AVAILABLE_FOR_DELIVERY_MODE" };
        }
        if (!appointment.patientRecordingConsentAt || !appointment.providerRecordingConsentAt) {
          throw { status: 409, message: "Both patient and provider must consent before recording starts", code: "RECORDING_CONSENT_REQUIRED" };
        }
        if (appointment.sessionStarted || appointment.status === "InProgress") {
          throw { status: 409, message: "The video session has already started", code: "SESSION_ALREADY_STARTED" };
        }

        const window = isWithinVideoWindow(appointment);
        if (!window.ok) {
          throw { status: 403, message: window.reason, code: "VIDEO_WINDOW_CLOSED" };
        }

        // LiveKit verifies that both the patient and provider are connected before starting Egress.
        const egress = await VideoService.startRoomRecording(
          roomName,
          appointmentId as string,
          [appointment.patientId, appointment.providerId],
        );
        startedEgressId = egress.egressId;

        const configuredRetentionDays = Number(process.env.RECORDING_RETENTION_DAYS ?? 10);
        const retentionDays = Number.isFinite(configuredRetentionDays) && configuredRetentionDays > 0
          ? Math.floor(configuredRetentionDays)
          : 10;

        await client.query(
          `INSERT INTO public."VideoRecording"
             ("appointmentId", "livekitEgressId", "storageUrl", "status", "expiresAt")
           VALUES ($1, $2, $3, 'processing', NOW() + ($4::int * INTERVAL '1 day'))`,
          [appointmentId, egress.egressId, egress.filepath, retentionDays],
        );

        const updateResult = await client.query(
          `UPDATE public."Appointment"
           SET "status" = 'InProgress',
               "sessionStarted" = TRUE,
               "sessionStartedAt" = COALESCE("sessionStartedAt", NOW())
           WHERE "appointmentId" = $1 AND "status" = 'Confirmed' AND COALESCE("sessionStarted", FALSE) = FALSE
           RETURNING "sessionStartedAt"`,
          [appointmentId],
        );
        if (!updateResult.rows[0]) {
          throw { status: 409, message: "Appointment is no longer in a startable state", code: "APPOINTMENT_STATE_CHANGED" };
        }

        await client.query("COMMIT");
        transactionOpen = false;
        startedAt = updateResult.rows[0].sessionStartedAt || new Date();
      } catch (error) {
        if (transactionOpen) {
          try { await client.query("ROLLBACK"); } catch (rollbackError) {
            console.error("[Video] Failed to rollback start transaction:", rollbackError);
          }
        }
        if (startedEgressId) {
          try {
            await VideoService.stopRoomRecording(startedEgressId);
          } catch (stopError) {
            console.error("[Video] Failed to stop Egress after start transaction failed:", stopError);
          }
        }
        throw error;
      } finally {
        client.release();
      }

      // Generate the provider's token after the database transaction is committed.
      // A token-generation failure must not stop a recording that is already active.
      const roomData = await VideoService.generateRoomToken(roomName, userId, userRole || "provider");
      res.json({
        success: true,
        message: "Video session started and recording is active. Patient may already be waiting in the room.",
        data: { ...roomData, sessionStarted: true, startedAt },
      });
    },
  );

  /**
   * المريض أو المزود: الحصول على توكن الدخول
   * GET /api/v1/video/token/:appointmentId
   */
  static getRoomToken = catchAsync(
    async (req: Request, res: Response, _next: NextFunction): Promise<void> => {
      const { appointmentId } = req.params;
      const userId = (req as any).user?.userId;
      const userRole = (req as any).user?.role;

      if (!userId) {
        res.status(401).json({
          success: false,
          message: "Unauthorized. Please login first.",
          code: "UNAUTHORIZED",
        });
        return;
      }

      const appointment = await loadAppointment(appointmentId as string);
      if (!appointment) {
        res.status(404).json({
          success: false,
          message: "Appointment not found",
          code: "NOT_FOUND",
        });
        return;
      }

      const isPatient = appointment.patientId === userId;
      const isProvider = appointment.providerId === userId;
      if (String(appointment.deliveryMode || "").toLowerCase() !== "online") {
        res.status(400).json({ success: false, message: "Video is available only for Online services", code: "VIDEO_NOT_AVAILABLE_FOR_DELIVERY_MODE" });
        return;
      }
      if (!isPatient && !isProvider) {
        res.status(403).json({
          success: false,
          message:
            "Access denied. You are not a participant in this appointment.",
          code: "FORBIDDEN",
        });
        return;
      }

      const hasConsented = isPatient ? Boolean(appointment.patientRecordingConsentAt) : Boolean(appointment.providerRecordingConsentAt);
      if (!hasConsented) {
        res.status(409).json({ success: false, message: "Please provide recording consent before entering the video room", code: "RECORDING_CONSENT_REQUIRED" });
        return;
      }
      const window = isWithinVideoWindow(appointment);
      if (!window.ok) {
        res.status(403).json({ success: false, message: window.reason, code: "VIDEO_WINDOW_CLOSED" });
        return;
      }

      const sessionStarted = Boolean(appointment.sessionStarted);
      const startedAt = appointment.sessionStartedAt;
      // The patient receives a room token before the provider arrives and waits in the room.
      // No recording starts here; only POST /start starts the recorded consultation.

      const roomName = `medreach-appointment-${appointmentId}`;
      const roomData = await VideoService.generateRoomToken(
        roomName,
        userId,
        userRole || (isProvider ? "provider" : "patient"),
      );

      res.json({
        success: true,
        data: {
          ...roomData,
          sessionStarted: !!sessionStarted,
          startedAt: startedAt ?? null,
        },
      });
    },
  );

  /**
   * حالة الجلسة (هل بدأ الدكتور؟)
   * GET /api/v1/video/status/:appointmentId
   */
  static getSessionStatus = catchAsync(
    async (req: Request, res: Response, _next: NextFunction): Promise<void> => {
      const { appointmentId } = req.params;
      const userId = (req as any).user?.userId;
      const userRole = (req as any).user?.role;

      if (!userId) {
        res.status(401).json({
          success: false,
          message: "Unauthorized",
          code: "UNAUTHORIZED",
        });
        return;
      }

      const appointment = await loadAppointment(appointmentId as string);
      if (!appointment) {
        res.status(404).json({
          success: false,
          message: "Appointment not found",
          code: "NOT_FOUND",
        });
        return;
      }

      const isParticipant =
        appointment.patientId === userId ||
        appointment.providerId === userId;

      if (!isParticipant) {
        res.status(403).json({
          success: false,
          message: "Access denied",
          code: "FORBIDDEN",
        });
        return;
      }

      const sessionStarted = Boolean(appointment.sessionStarted);

      res.json({
        success: true,
        data: {
          sessionStarted: !!sessionStarted,
          startedAt: appointment.sessionStartedAt ?? null,
          appointmentStatus: appointment.status,
        },
      });
    },
  );

  /**
   * Webhook من LiveKit Egress عند انتهاء التسجيل
   * POST /api/v1/video/webhook/livekit
   */
  static livekitWebhook = catchAsync(
    async (req: Request, res: Response, _next: NextFunction): Promise<void> => {
      const authHeader = req.headers.authorization;
      const apiKey = process.env.LIVEKIT_API_KEY;
      const apiSecret = process.env.LIVEKIT_API_SECRET;
      const rawBody = (typeof req.body === "string" ? req.body : (req as any).rawBody) as string | undefined;
      if (!authHeader || !apiKey || !apiSecret || !rawBody) {
        res.status(401).json({ success: false, message: "Invalid webhook request", code: "INVALID_WEBHOOK" });
        return;
      }
      let verifiedEvent: any;
      try {
        const receiver = new WebhookReceiver(apiKey, apiSecret);
        verifiedEvent = await receiver.receive(rawBody, authHeader);
      } catch {
        res.status(401).json({ success: false, message: "Webhook signature verification failed", code: "INVALID_WEBHOOK_SIGNATURE" });
        return;
      }
      const payload = verifiedEvent || {};
      const event = payload.event || payload.type;
      const roomName = payload.room?.name || payload.roomName || payload.egressInfo?.roomName || "";
      const egressInfo = payload.egressInfo || payload.egress || {};

      const match = String(roomName).match(/medreach-appointment-(\d+)/);
      const appointmentId = match ? Number(match[1]) : null;

      if (!appointmentId) {
        res.status(200).json({ received: true, ignored: true });
        return;
      }

      if (event === "egress_ended" || event === "egress.ended") {
        const fileUrl =
          egressInfo.file?.location ||
          egressInfo.fileResults?.[0]?.location ||
          egressInfo.downloadUrl ||
          null;

        const egressId = egressInfo.egressId || egressInfo.egress_id || null;
        if (egressId) {
          await pool.query(
            `UPDATE public."VideoRecording" SET "status" = $1, "updatedAt" = NOW(), "rawPayload" = $2 WHERE "livekitEgressId" = $3`,
            [fileUrl ? "ready" : "failed", JSON.stringify(payload), egressId],
          );
        }

        const appointmentState = await pool.query(
          `SELECT "status" FROM public."Appointment" WHERE "appointmentId" = $1`,
          [appointmentId],
        );
        if (appointmentState.rows[0]?.status === "InProgress") {
          await transitionAppointmentStatus(appointmentId, "Completed");
        }
        await pool.query(
          `UPDATE public."Appointment" SET "sessionStarted" = FALSE WHERE "appointmentId" = $1`,
          [appointmentId],
        );
      }

      res.status(200).json({ received: true });
    },
  );

  /**
   * للأدمن فقط: قائمة التسجيلات
   * GET /api/v1/video/recordings
   */
  static listRecordings = catchAsync(
    async (req: Request, res: Response, _next: NextFunction): Promise<void> => {
      const reviewer = (req as any).user;
      if (!isRecordingReviewer(reviewer)) {
        res.status(403).json({
          success: false,
          message: "Admin only",
          code: "FORBIDDEN",
        });
        return;
      }

      const appointmentId = req.query.appointmentId
        ? Number(req.query.appointmentId)
        : undefined;

      const recordings = await VideoRecordingModel.list({ appointmentId });
      res.json({
        success: true,
        data: { recordings },
      });
    },
  );

  /**
   * للأدمن فقط: تفاصيل تسجيل واحد
   * GET /api/v1/video/recordings/:recordingId
   */
  static getRecording = catchAsync(
    async (req: Request, res: Response, _next: NextFunction): Promise<void> => {
      const reviewer = (req as any).user;
      if (!isRecordingReviewer(reviewer)) {
        res.status(403).json({
          success: false,
          message: "Admin only",
          code: "FORBIDDEN",
        });
        return;
      }

      const recording = await VideoRecordingModel.findById(
        req.params.recordingId as string,
      );
      if (!recording) {
        res.status(404).json({
          success: false,
          message: "Recording not found",
          code: "NOT_FOUND",
        });
        return;
      }

      const { storageUrl: _storageUrl, rawPayload: _rawPayload, ...safeRecording } = recording;
      res.json({ success: true, data: { recording: safeRecording } });
    },
  );
}
