import type { Request, Response } from "express";
import { AppointmentModel } from "./appointment.model.js";
import { catchAsync } from "../../utils/catchAsync.js";
import { errorResponse, successResponse } from "../../utils/response.utils.js";
import { cancelAppointmentWithRefund } from "./appointment.service.js";
import { pool } from "../../config/dbconfig.js";

export class AppointmentController {
  static create = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      if (!user) {
        res
          .status(401)
          .json(errorResponse("Not authenticated", "UNAUTHORIZED"));
        return;
      }

      const {
        providerServiceId,
        appointmentDate,
        startTime,
        visitAddress,
        visitNotes,
      } = req.body;

      if (!providerServiceId || !appointmentDate || !startTime) {
        res
          .status(400)
          .json(
            errorResponse(
              "providerServiceId, appointmentDate, and startTime are required (endTime and price are calculated by the server)",
              "MISSING_FIELDS",
            ),
          );
        return;
      }

      const appointment = await AppointmentModel.book({
        patientId: user.userId,
        providerServiceId: Number(providerServiceId),
        appointmentDate,
        startTime,
        visitAddress,
        visitNotes,
      });

      res
        .status(201)
        .json(
          successResponse({ appointment }, "Appointment created successfully"),
        );
    },
  );

  static myAppointments = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      if (!user) {
        res
          .status(401)
          .json(errorResponse("Not authenticated", "UNAUTHORIZED"));
        return;
      }

      const status = req.query.status as string | undefined;
      const appointments = await AppointmentModel.listByPatient(
        user.userId,
        status,
      );
      res.json(
        successResponse({ appointments }, "Appointments fetched successfully"),
      );
    },
  );

  static getById = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      if (!user) {
        res
          .status(401)
          .json(errorResponse("Not authenticated", "UNAUTHORIZED"));
        return;
      }

      const id = req.params.id as string;
      const appointment = await AppointmentModel.findById(id);
      if (!appointment) {
        res
          .status(404)
          .json(errorResponse("Appointment not found", "NOT_FOUND"));
        return;
      }

      // تحقق الملكية بدقة: المريض، المزود المالك، الأدمن، أو المؤسسة المالكة للموعد حصراً
      const isPatient = appointment.patientId === user.userId;
      const isProvider =
        user.role === "provider" &&
        (await AppointmentModel.isProviderOwner(id, user.userId));

      let isOrganizer = false;
      if (user.role === "organization") {
        const meta = await pool.query(
          `SELECT pa."organizerId"
           FROM public."Appointment" a
           JOIN public."ProviderService" ps ON ps."providerServiceId" = a."providerServiceId"
           JOIN public."ProviderAssignment" pa ON pa."assignmentId" = ps."assignmentId"
           WHERE a."appointmentId" = $1`,
          [id],
        );
        isOrganizer = meta.rows[0]?.organizerId === user.userId;
      }

      const isPrivileged = user.role === "admin" || isOrganizer;

      if (!isPatient && !isProvider && !isPrivileged) {
        res.status(403).json(errorResponse("Forbidden", "FORBIDDEN"));
        return;
      }

      res.json(successResponse({ appointment }));
    },
  );

  static cancel = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      if (!user) {
        res
          .status(401)
          .json(errorResponse("Not authenticated", "UNAUTHORIZED"));
        return;
      }

      const id = req.params.id as string;
      const appointment = await AppointmentModel.findById(id);
      if (!appointment) {
        res
          .status(404)
          .json(errorResponse("Appointment not found", "NOT_FOUND"));
        return;
      }

      const isPatient = appointment.patientId === user.userId;
      const isProvider =
        user.role === "provider" &&
        (await AppointmentModel.isProviderOwner(id, user.userId));

      let isOrganizer = false;
      if (user.role === "organization") {
        const meta = await pool.query(
          `SELECT pa."organizerId"
           FROM public."Appointment" a
           JOIN public."ProviderService" ps ON ps."providerServiceId" = a."providerServiceId"
           JOIN public."ProviderAssignment" pa ON pa."assignmentId" = ps."assignmentId"
           WHERE a."appointmentId" = $1`,
          [id],
        );
        isOrganizer = meta.rows[0]?.organizerId === user.userId;
      }

      const isPrivileged = user.role === "admin" || isOrganizer;

      if (!isPatient && !isProvider && !isPrivileged) {
        res.status(403).json(errorResponse("Forbidden", "FORBIDDEN"));
        return;
      }

      const cancelledBy =
        user.role === "patient"
          ? "Patient"
          : user.role === "provider"
            ? "Provider"
            : user.role === "organization"
              ? "Organizer"
              : "Admin";

      const configuredPatientRefundPercent = process.env.PATIENT_CANCELLATION_REFUND_PERCENT?.trim();
      const parsedPatientRefundPercent = configuredPatientRefundPercent ? Number(configuredPatientRefundPercent) : Number.NaN;
      if (user.role === "patient" && configuredPatientRefundPercent && (!Number.isFinite(parsedPatientRefundPercent) || parsedPatientRefundPercent < 0 || parsedPatientRefundPercent > 100)) {
        res.status(500).json({ success: false, message: "PATIENT_CANCELLATION_REFUND_PERCENT must be a number from 0 to 100", code: "INVALID_REFUND_POLICY" });
        return;
      }
      const refundPercent = user.role === "patient"
        ? (Number.isFinite(parsedPatientRefundPercent) ? parsedPatientRefundPercent : null)
        : 100;

      const cancellation = await cancelAppointmentWithRefund(id, cancelledBy, refundPercent);
      res.json(successResponse(cancellation, "Appointment cancelled; refund obligation recorded"));
    },
  );
}
