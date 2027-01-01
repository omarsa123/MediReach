import type { Request, Response } from "express";
import { MedicalModel } from "../medical.model.js";
import { catchAsync } from "../../../utils/catchAsync.js";
import {
  errorResponse,
  successResponse,
} from "../../../utils/response.utils.js";
import { canAccessAppointment } from "./medical-access.js";

function resolveStoredFileType(fileName: string, requested?: string): string {
  const allowed = new Set(["PDF", "JPG", "JPEG", "PNG", "DOC", "DOCX", "Other"]);
  const candidate = String(requested || "").toUpperCase();
  if (allowed.has(candidate)) return candidate;
  const extension = String(fileName).split(".").pop()?.toUpperCase() || "";
  return allowed.has(extension) ? extension : "Other";
}

function resolveDocumentDescription(description?: string, notes?: string, documentType?: string): string | null {
  const noteText = String(description ?? notes ?? "").trim();
  const category = String(documentType || "").trim();
  if (category && !["PDF", "JPG", "JPEG", "PNG", "DOC", "DOCX", "OTHER"].includes(category.toUpperCase())) {
    return [category ? `Category: ${category}` : "", noteText].filter(Boolean).join("\n") || null;
  }
  return noteText || null;
}

export class MedicalDocumentsController {
  static listDocuments = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      if (!user) {
        res.status(401).json(errorResponse("Unauthorized", "UNAUTHORIZED"));
        return;
      }
      const documents = await MedicalModel.listDocuments(user.userId);
      res.json(successResponse({ documents }));
    },
  );

  static getDocument = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      if (!user) {
        res.status(401).json(errorResponse("Unauthorized", "UNAUTHORIZED"));
        return;
      }
      const documentId = String(req.params.documentId || "");
      const document = await MedicalModel.getDocument(documentId);
      if (!document) {
        res.status(404).json(errorResponse("Document not found", "NOT_FOUND"));
        return;
      }

      const hasAccess = await MedicalModel.canAccessDocument(
        user.userId,
        user.role,
        document.patientId,
      );
      if (!hasAccess) {
        res.status(403).json(errorResponse("Forbidden", "FORBIDDEN"));
        return;
      }

      res.json(successResponse({ document }));
    },
  );

  static createDocument = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      if (!user) {
        res.status(401).json(errorResponse("Unauthorized", "UNAUTHORIZED"));
        return;
      }
      const { fileName: suppliedFileName, title, fileType, documentType, fileUrl, fileBase64, description, notes } = req.body;
      const fileName = String(suppliedFileName || title || "").trim();

      let finalUrl = fileUrl as string | undefined;

      if (fileBase64) {
        const { StorageService } =
          await import("../../../services/storage.service.js");
        finalUrl = await StorageService.uploadMedicalFile({
          base64Data: fileBase64,
          ownerId: user.userId,
          kind: "medical-document",
          fileName,
          maxSizeMb: 20,
        });
      }

      if (!fileName || !finalUrl) {
        res
          .status(400)
          .json(
            errorResponse(
              "fileName and (fileUrl or fileBase64) are required",
              "MISSING_FIELDS",
            ),
          );
        return;
      }
      const document = await MedicalModel.createDocument({
        patientId: user.userId,
        fileName,
        fileType: resolveStoredFileType(fileName, fileType),
        fileUrl: finalUrl,
        description: resolveDocumentDescription(description, notes, documentType),
      });
      res.status(201).json(successResponse({ document }, "Document uploaded"));
    },
  );

  static updateDocument = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      if (!user) {
        res.status(401).json(errorResponse("Unauthorized", "UNAUTHORIZED"));
        return;
      }
      const documentId = String(req.params.documentId || "");

      const existingDoc = await MedicalModel.getDocument(
        documentId,
        user.userId,
      );
      if (!existingDoc) {
        res.status(404).json(errorResponse("Document not found", "NOT_FOUND"));
        return;
      }

      const { fileName: suppliedFileName, title, fileType, documentType, fileUrl, fileBase64, description, notes } = req.body;
      const fileName = suppliedFileName || title;
      let finalUrl = fileUrl as string | undefined;

      if (fileBase64) {
        const { StorageService } =
          await import("../../../services/storage.service.js");
        finalUrl = await StorageService.uploadMedicalFile({
          base64Data: fileBase64,
          ownerId: user.userId,
          kind: "medical-document",
          fileName: fileName || existingDoc.fileName,
          maxSizeMb: 20,
        });
      }

      const updated = await MedicalModel.updateDocument(
        documentId,
        user.userId,
        {
          fileName,
          fileType: fileType ? resolveStoredFileType(String(fileName || existingDoc.fileName), fileType) : undefined,
          fileUrl: finalUrl,
          description: (description !== undefined || notes !== undefined || documentType !== undefined)
            ? resolveDocumentDescription(description, notes, documentType)
            : undefined,
        },
      );
      if (!updated) {
        res.status(404).json(errorResponse("Document not found", "NOT_FOUND"));
        return;
      }
      res.json(successResponse({ document: updated }, "Document updated"));
    },
  );

  static deleteDocument = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      if (!user) {
        res.status(401).json(errorResponse("Unauthorized", "UNAUTHORIZED"));
        return;
      }
      const documentId = String(req.params.documentId || "");
      const deleted = await MedicalModel.deleteDocument(
        documentId,
        user.userId,
      );
      if (!deleted) {
        res.status(404).json(errorResponse("Document not found", "NOT_FOUND"));
        return;
      }
      res.json(successResponse({ document: deleted }, "Document deleted"));
    },
  );
}
