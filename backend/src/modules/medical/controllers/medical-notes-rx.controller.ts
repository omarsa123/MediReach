import type { Request, Response } from "express";
import { MedicalModel } from "../medical.model.js";
import { catchAsync } from "../../../utils/catchAsync.js";
import { errorResponse, successResponse } from "../../../utils/response.utils.js";
import { canAccessAppointment } from "./medical-access.js";

function toPrescriptionDescription(body: any): string {
  if (typeof body?.description === "string" && body.description.trim()) {
    return body.description.trim();
  }
  const medications = Array.isArray(body?.medications) ? body.medications : [];
  const medicationLines = medications.map((item: any, index: number) => {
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
    medicationLines.length ? `Medications:\n${medicationLines.join("\n")}` : "",
    notes ? `Instructions: ${notes}` : "",
  ].filter(Boolean).join("\n\n");
}

export class MedicalNotesPrescriptionsController {
  // ---------- Notes ----------
  static getNote = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      if (!user) {
        res.status(401).json(errorResponse("Unauthorized", "UNAUTHORIZED"));
        return;
      }
      const appointmentId = String(req.params.appointmentId || "");
      const parties = await MedicalModel.getAppointmentParties(appointmentId);
      if (!parties) {
        res
          .status(404)
          .json(errorResponse("Appointment not found", "NOT_FOUND"));
        return;
      }
      if (!canAccessAppointment(user, parties)) {
        res.status(403).json(errorResponse("Forbidden", "FORBIDDEN"));
        return;
      }
      const note = await MedicalModel.getNoteByAppointment(appointmentId);
      if (!note) {
        res.status(404).json(errorResponse("Note not found", "NOT_FOUND"));
        return;
      }
      res.json(successResponse({ note }));
    },
  );

  static listMyNotes = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      if (!user) {
        res.status(401).json(errorResponse("Unauthorized", "UNAUTHORIZED"));
        return;
      }
      const notes = await MedicalModel.listNotesByPatient(user.userId);
      res.json(successResponse({ notes }));
    },
  );

  static listProviderNotes = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      if (!user) {
        res.status(401).json(errorResponse("Unauthorized", "UNAUTHORIZED"));
        return;
      }
      const notes = await MedicalModel.listNotesByProvider(user.userId);
      res.json(successResponse({ notes }));
    },
  );

  static upsertNote = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      if (!user) {
        res.status(401).json(errorResponse("Unauthorized", "UNAUTHORIZED"));
        return;
      }
      const { appointmentId, content } = req.body;
      if (!appointmentId || content === undefined) {
        res
          .status(400)
          .json(
            errorResponse(
              "appointmentId and content are required",
              "MISSING_FIELDS",
            ),
          );
        return;
      }

      const parties = await MedicalModel.getAppointmentParties(appointmentId);
      if (!parties) {
        res
          .status(404)
          .json(errorResponse("Appointment not found", "NOT_FOUND"));
        return;
      }
      if (parties.providerId !== user.userId) {
        res.status(403).json(errorResponse("Forbidden", "FORBIDDEN"));
        return;
      }

      const note = await MedicalModel.upsertNote({
        appointmentId: Number(appointmentId),
        patientId: parties.patientId,
        providerId: user.userId,
        content,
      });
      res.status(201).json(successResponse({ note }, "Medical note saved"));
    },
  );

  // ---------- Prescriptions ----------
  static getPrescription = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      if (!user) {
        res.status(401).json(errorResponse("Unauthorized", "UNAUTHORIZED"));
        return;
      }
      const appointmentId = String(req.params.appointmentId || "");
      const parties = await MedicalModel.getAppointmentParties(appointmentId);
      if (!parties) {
        res
          .status(404)
          .json(errorResponse("Appointment not found", "NOT_FOUND"));
        return;
      }
      if (!canAccessAppointment(user, parties)) {
        res.status(403).json(errorResponse("Forbidden", "FORBIDDEN"));
        return;
      }
      const prescription =
        await MedicalModel.getPrescriptionByAppointment(appointmentId);
      if (!prescription) {
        res
          .status(404)
          .json(errorResponse("Prescription not found", "NOT_FOUND"));
        return;
      }
      res.json(successResponse({ prescription }));
    },
  );

  static listMyPrescriptions = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      if (!user) {
        res.status(401).json(errorResponse("Unauthorized", "UNAUTHORIZED"));
        return;
      }
      const prescriptions = await MedicalModel.listPrescriptionsByPatient(
        user.userId,
      );
      res.json(successResponse({ prescriptions }));
    },
  );

  static listProviderPrescriptions = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      if (!user) {
        res.status(401).json(errorResponse("Unauthorized", "UNAUTHORIZED"));
        return;
      }
      const prescriptions = await MedicalModel.listPrescriptionsByProvider(
        user.userId,
      );
      res.json(successResponse({ prescriptions }));
    },
  );

  static createPrescription = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      if (!user) {
        res.status(401).json(errorResponse("Unauthorized", "UNAUTHORIZED"));
        return;
      }
      const { appointmentId } = req.body;
      const description = toPrescriptionDescription(req.body);
      if (!appointmentId || !description) {
        res
          .status(400)
          .json(
            errorResponse(
              "appointmentId and description are required",
              "MISSING_FIELDS",
            ),
          );
        return;
      }

      const parties = await MedicalModel.getAppointmentParties(appointmentId);
      if (!parties) {
        res
          .status(404)
          .json(errorResponse("Appointment not found", "NOT_FOUND"));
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
        .json(successResponse({ prescription }, "Prescription saved"));
    },
  );

}
