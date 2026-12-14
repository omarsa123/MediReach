import { Router } from "express";
import { ProviderProfileController } from "./controllers/provider-profile.controller.js";
import { ProviderOpsController } from "./controllers/provider-ops.controller.js";
import {
  authorizeRoles,
  requireAuth,
} from "../../middleware/auth.middleware.js";

const providerRouter = Router();

providerRouter.get(
  "/profile",
  requireAuth,
  authorizeRoles("provider"),
  ProviderProfileController.getProfile,
);
providerRouter.patch(
  "/profile",
  requireAuth,
  authorizeRoles("provider"),
  ProviderProfileController.updateProfile,
);

// (Schedules)
providerRouter.get(
  "/schedules",
  requireAuth,
  authorizeRoles("provider"),
  ProviderProfileController.listSchedules,
);
providerRouter.post(
  "/schedules",
  requireAuth,
  authorizeRoles("provider"),
  ProviderProfileController.createSchedule,
);
providerRouter.patch(
  "/schedules/:scheduleId",
  requireAuth,
  authorizeRoles("provider"),
  ProviderProfileController.updateSchedule,
);
providerRouter.delete(
  "/schedules/:scheduleId",
  requireAuth,
  authorizeRoles("provider"),
  ProviderProfileController.deleteSchedule,
);

//Dashboard
providerRouter.get(
  "/dashboard",
  requireAuth,
  authorizeRoles("provider"),
  ProviderOpsController.getDashboard,
);
providerRouter.get(
  "/assignments",
  requireAuth,
  authorizeRoles("provider"),
  ProviderOpsController.listAssignments,
);
providerRouter.get(
  "/patients",
  requireAuth,
  authorizeRoles("provider"),
  ProviderOpsController.listPatients,
);
providerRouter.get(
  "/patients/:patientId",
  requireAuth,
  authorizeRoles("provider"),
  ProviderOpsController.getPatientById,
);

// 4.Appointments
providerRouter.get(
  "/appointments",
  requireAuth,
  authorizeRoles("provider"),
  ProviderOpsController.listAppointments,
);
providerRouter.get(
  "/appointments/:appointmentId",
  requireAuth,
  authorizeRoles("provider"),
  ProviderOpsController.getAppointmentById,
);
providerRouter.patch(
  "/appointments/:appointmentId/status",
  requireAuth,
  authorizeRoles("provider"),
  ProviderOpsController.updateAppointmentStatus,
);

// 5.(Prescriptions & Medical Notes)
providerRouter.get(
  "/prescriptions",
  requireAuth,
  authorizeRoles("provider"),
  ProviderOpsController.listProviderPrescriptions,
);
providerRouter.post(
  "/prescriptions",
  requireAuth,
  authorizeRoles("provider"),
  ProviderOpsController.createPrescription,
);
providerRouter.get(
  "/medical-notes",
  requireAuth,
  authorizeRoles("provider"),
  ProviderOpsController.listProviderMedicalNotes,
);
providerRouter.post(
  "/medical-notes",
  requireAuth,
  authorizeRoles("provider"),
  ProviderOpsController.upsertMedicalNote,
);

// 6. online room
providerRouter.get(
  "/online-room",
  requireAuth,
  authorizeRoles("provider"),
  ProviderOpsController.getOnlineRoom,
);
providerRouter.post(
  "/online-room",
  requireAuth,
  authorizeRoles("provider"),
  ProviderOpsController.upsertOnlineRoom,
);
providerRouter.get(
  "/reviews",
  requireAuth,
  authorizeRoles("provider"),
  ProviderOpsController.getProviderReviews,
);

export { providerRouter };
