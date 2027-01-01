import type { Request, Response } from "express";

import { StorageService } from "../../../services/storage.service.js";
import { catchAsync } from "../../../utils/catchAsync.js";
import {
  errorResponse,
  successResponse,
} from "../../../utils/response.utils.js";
import { ProviderProfileRepository } from "../repositories/provider-profile.repository.js";

export class ProviderProfileController {
  static getProfile = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      if (!user) {
        res
          .status(401)
          .json(errorResponse("Not authenticated", "UNAUTHORIZED"));
        return;
      }

      const providerProfile =
        await ProviderProfileRepository.findProviderProfile(user.userId);
      if (!providerProfile) {
        res
          .status(404)
          .json(errorResponse("Provider profile not found", "NOT_FOUND"));
        return;
      }

      res.json(successResponse({ provider: providerProfile }));
    },
  );

  static updateProfile = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      if (!user) {
        res
          .status(401)
          .json(errorResponse("Not authenticated", "UNAUTHORIZED"));
        return;
      }

      const payload = { ...req.body };
      const rawImage =
        payload.profileImageBase64 ??
        (typeof payload.profilePictureUrl === "string" &&
        payload.profilePictureUrl.startsWith("data:image/")
          ? payload.profilePictureUrl
          : undefined);

      if (rawImage) {
        payload.profilePictureUrl = await StorageService.uploadProfileImage(
          rawImage,
          user.userId,
        );
        delete payload.profileImageBase64;
      }

      const updatedProfile =
        await ProviderProfileRepository.updateProviderProfile(
          user.userId,
          payload,
        );
      if (!updatedProfile) {
        res
          .status(404)
          .json(errorResponse("Provider profile not found", "NOT_FOUND"));
        return;
      }

      res.json(
        successResponse(
          { provider: updatedProfile },
          "Provider profile updated successfully",
        ),
      );
    },
  );

  static listSchedules = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      if (!user) {
        res
          .status(401)
          .json(errorResponse("Not authenticated", "UNAUTHORIZED"));
        return;
      }

      const schedules = await ProviderProfileRepository.listSchedules(
        user.userId,
      );
      res.json(successResponse({ schedules }));
    },
  );

  static createSchedule = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      if (!user) {
        res
          .status(401)
          .json(errorResponse("Not authenticated", "UNAUTHORIZED"));
        return;
      }

      const { assignmentId, dayOfWeek, startTime, endTime, deliveryMode } =
        req.body;
      if (
        !assignmentId ||
        !dayOfWeek ||
        !startTime ||
        !endTime ||
        !deliveryMode
      ) {
        res
          .status(400)
          .json(
            errorResponse(
              "assignmentId, dayOfWeek, startTime, endTime, and deliveryMode are required",
              "MISSING_FIELDS",
            ),
          );
        return;
      }

      const schedule = await ProviderProfileRepository.createSchedule(
        user.userId,
        {
          assignmentId: Number(assignmentId),
          dayOfWeek,
          startTime,
          endTime,
          deliveryMode,
        },
      );

      res
        .status(201)
        .json(successResponse({ schedule }, "Schedule created successfully"));
    },
  );

  static updateSchedule = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      if (!user) {
        res
          .status(401)
          .json(errorResponse("Not authenticated", "UNAUTHORIZED"));
        return;
      }

      const scheduleId = Number(req.params.scheduleId);
      if (!scheduleId) {
        res
          .status(400)
          .json(errorResponse("scheduleId is required", "MISSING_SCHEDULE_ID"));
        return;
      }

      const updated = await ProviderProfileRepository.updateSchedule(
        user.userId,
        scheduleId,
        req.body,
      );
      if (!updated) {
        res.status(404).json(errorResponse("Schedule not found", "NOT_FOUND"));
        return;
      }

      res.json(
        successResponse({ schedule: updated }, "Schedule updated successfully"),
      );
    },
  );

  static deleteSchedule = catchAsync(
    async (req: Request, res: Response): Promise<void> => {
      const user = (req as any).user;
      if (!user) {
        res
          .status(401)
          .json(errorResponse("Not authenticated", "UNAUTHORIZED"));
        return;
      }

      const scheduleId = Number(req.params.scheduleId);
      if (!scheduleId) {
        res
          .status(400)
          .json(errorResponse("scheduleId is required", "MISSING_SCHEDULE_ID"));
        return;
      }

      const deleted = await ProviderProfileRepository.deleteSchedule(
        user.userId,
        scheduleId,
      );
      if (!deleted) {
        res.status(404).json(errorResponse("Schedule not found", "NOT_FOUND"));
        return;
      }

      res.json(
        successResponse(
          { schedule: deleted },
          "Schedule deactivated successfully",
        ),
      );
    },
  );
}
