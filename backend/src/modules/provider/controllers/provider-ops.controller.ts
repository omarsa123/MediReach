import type { Request, Response } from "express";
import { ProviderAppointmentsRepository } from "../repositories/provider-appointments.repository.js";
import { catchAsync } from "../../../utils/catchAsync.js";
import {
  errorResponse,
  successResponse,
} from "../../../utils/response.utils.js";
import { RateModel } from "../../rate/rate.model.js";
import { MedicalModel } from "../../medical/medical.model.js";
function toPrescriptionDescription(body: any): string {
  if (typeof body?.description === "string" && body.description.trim()) {
    return body.description.trim();
  }
  const medications = Array.isArray(body?.medications) ? body.medications : [];
  const lines = medications.map((item: any, index: number) => {
    const parts = [
      item?.name,
      item?.dosage ? `Dosage: ${item.dosage}` : null,
      item?.frequency ? `Frequency: ${item.frequency}` : null,
      item?.duration ? `Duration: ${item.duration}` : null,
    ].filter(Boolean);
    return parts.length ? `${index + 1}. ${parts.join(" | ")}` : null;
  }).filter(Boolean);
  const notes = typeof body?.notes === "string" ? body.notes.trim() : "";
  return [
    lines.length ? `Medications:\n${lines.join("\n")}` : "",
    notes ? `Instructions: ${notes}` : "",
  ].filter(Boolean).join("\n\n");
}

export class ProviderOpsController {
  static listAppointments = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      if (!user) {
        res
          .status(401)
          .json(errorResponse("Not authenticated", "UNAUTHORIZED"));
        return;
      }

      const appointments =
        await ProviderAppointmentsRepository.listAppointments(
          user.userId,
          req.query.status as string | undefined,
        );

      res.json(successResponse({ appointments }));
    },
  );

  static updateAppointmentStatus = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      if (!user) {
        res
          .status(401)
          .json(errorResponse("Not authenticated", "UNAUTHORIZED"));
        return;
      }

      const appointmentId = String(req.params.appointmentId || "").trim();
      const rawStatus = String(req.body?.status || "")
        .trim()
        .toLowerCase();

      // خريطة لتوحيد وتحويل أي صيغة (سمول/كابيتال) إلى الصيغة القياسية للداتابيز
      const statusMap: Record<
        string,
        "Confirmed" | "InProgress" | "Completed" | "Cancelled"
      > = {
        confirmed: "Confirmed",
        inprogress: "InProgress",
        completed: "Completed",
        cancelled: "Cancelled",
      };

      const nextStatus = statusMap[rawStatus];

      if (!nextStatus) {
        res
          .status(400)
          .json(
            errorResponse(
              "Invalid status. Allowed: Confirmed, InProgress, Completed, Cancelled",
              "INVALID_STATUS",
            ),
          );
        return;
      }

      const updated =
        await ProviderAppointmentsRepository.updateAppointmentStatus(
          user.userId,
          appointmentId,
          nextStatus,
        );

      if (!updated) {
        res
          .status(404)
          .json(errorResponse("Appointment not found", "NOT_FOUND"));
        return;
      }

      res.json(
        successResponse(
          { appointment: updated },
          "Appointment status updated successfully",
        ),
      );
    },
  );
  // ==========================================================================
  // الملفات الطبية، الروشتات، والملاحظات (Medical & Prescriptions)
  // ==========================================================================
  static createPrescription = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      const { appointmentId } = req.body;
      const description = toPrescriptionDescription(req.body);

      if (!appointmentId || !description) {
        res.status(400).json(
          errorResponse(
            "appointmentId and either description or medications are required",
            "MISSING_FIELDS",
          ),
        );
        return;
      }

      const parties = await MedicalModel.getAppointmentParties(appointmentId);
      if (!parties) {
        res.status(404).json(errorResponse("Appointment not found", "NOT_FOUND"));
        return;
      }
      if (parties.providerId !== user.userId) {
        res.status(403).json(errorResponse("Forbidden", "FORBIDDEN"));
        return;
      }

      const prescription = await MedicalModel.createPrescription({
        appointmentId: Number(appointmentId),
        patientId: parties.patientId,
        providerId: user.userId,
        description,
      });

      res
        .status(201)
        .json(
          successResponse(
            { prescription },
            "Prescription created successfully",
          ),
        );
    },
  );

  static listProviderPrescriptions = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      const prescriptions = await MedicalModel.listPrescriptionsByProvider(
        user.userId,
      );
      res.json(successResponse({ prescriptions }));
    },
  );

  static upsertMedicalNote = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      const { appointmentId, patientId, content } = req.body;

      if (!appointmentId || !patientId || !content) {
        res
          .status(400)
          .json(
            errorResponse(
              "appointmentId, patientId, and content are required",
              "MISSING_FIELDS",
            ),
          );
        return;
      }

      const note = await MedicalModel.upsertNote({
        appointmentId: Number(appointmentId),
        patientId,
        providerId: user.userId,
        content,
      });

      res.json(successResponse({ note }, "Medical note saved successfully"));
    },
  );

  static listProviderMedicalNotes = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      const notes = await MedicalModel.listNotesByProvider(user.userId);
      res.json(successResponse({ notes }));
    },
  );

  // ==========================================================================
  // إدارة غرفة الكشف الأونلاين (OnlineRoom)
  // ==========================================================================
  static getOnlineRoom = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      const room = await MedicalModel.getOnlineRoom(user.userId);
      res.json(successResponse({ room }));
    },
  );

  static upsertOnlineRoom = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      const { roomLink, status } = req.body;

      if (!roomLink) {
        res
          .status(400)
          .json(errorResponse("roomLink is required", "MISSING_ROOM_LINK"));
        return;
      }

      const room = await MedicalModel.upsertOnlineRoom({
        providerId: user.userId,
        roomLink,
        status,
      });

      res.json(successResponse({ room }, "Online room updated successfully"));
    },
  );

  // ==========================================================================
  //(Provider Ratings & Reviews)
  // ==========================================================================
  static getProviderReviews = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      const [reviews, stats] = await Promise.all([
        RateModel.listByProvider(user.userId),
        RateModel.averageForProvider(user.userId),
      ]);

      res.json(
        successResponse({
          averageRating: Number(stats?.averageRating || 0),
          totalRatings: Number(stats?.totalRatings || 0),
          reviews,
        }),
      );
    },
  );

  // ==========================================================================
  // Assignments / Patients / Dashboard / Single Appointment
  // ==========================================================================
  static listAssignments = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      if (!user?.userId) {
        res
          .status(401)
          .json(errorResponse("Not authenticated", "UNAUTHORIZED"));
        return;
      }
      const assignments = await ProviderAppointmentsRepository.listAssignments(
        user.userId,
      );
      res.json(successResponse({ assignments }));
    },
  );

  static getAppointmentById = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      if (!user?.userId) {
        res
          .status(401)
          .json(errorResponse("Not authenticated", "UNAUTHORIZED"));
        return;
      }
      const appointmentId = String(req.params.appointmentId || "").trim();
      if (!appointmentId) {
        res
          .status(400)
          .json(
            errorResponse(
              "appointmentId is required",
              "MISSING_APPOINTMENT_ID",
            ),
          );
        return;
      }
      const appointment =
        await ProviderAppointmentsRepository.getAppointmentById(
          user.userId,
          appointmentId,
        );
      if (!appointment) {
        res
          .status(404)
          .json(errorResponse("Appointment not found", "NOT_FOUND"));
        return;
      }
      res.json(successResponse({ appointment }));
    },
  );

  static listPatients = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      if (!user?.userId) {
        res
          .status(401)
          .json(errorResponse("Not authenticated", "UNAUTHORIZED"));
        return;
      }
      const patients = await ProviderAppointmentsRepository.listPatients(
        user.userId,
      );
      res.json(successResponse({ patients }));
    },
  );

  static getPatientById = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      if (!user?.userId) {
        res
          .status(401)
          .json(errorResponse("Not authenticated", "UNAUTHORIZED"));
        return;
      }
      const patientId = String(req.params.patientId || "").trim();
      if (!patientId) {
        res
          .status(400)
          .json(errorResponse("patientId is required", "MISSING_PATIENT_ID"));
        return;
      }
      const patient = await ProviderAppointmentsRepository.getPatientById(
        user.userId,
        patientId,
      );
      if (!patient) {
        res
          .status(404)
          .json(
            errorResponse(
              "Patient not found or no relationship with this provider",
              "NOT_FOUND",
            ),
          );
        return;
      }
      res.json(successResponse({ patient }));
    },
  );

  static getDashboard = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      if (!user?.userId) {
        res
          .status(401)
          .json(errorResponse("Not authenticated", "UNAUTHORIZED"));
        return;
      }
      const dashboard = await ProviderAppointmentsRepository.getDashboard(
        user.userId,
      );
      res.json(successResponse({ dashboard }));
    },
  );
}
