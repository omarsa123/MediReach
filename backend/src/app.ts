import "dotenv/config";
import express from "express";
import http from "http";
import { Server } from "socket.io";
import cors from "cors";
import helmet from "helmet";
import { connectDB } from "./config/dbconfig.js";
import { globalErrorHandler } from "./middleware/errorHandler.js";
import { EmailService } from "./services/email.service.js";

// Auth & User
import { authRouter } from "./modules/authUser/auth.routes.js";
import { userRouter } from "./modules/user/user.routes.js";

// Core modules
import { patientRouter } from "./modules/patient/patient.routes.js";
import { providerRouter } from "./modules/provider/provider.routes.js";
import { organizationRouter } from "./modules/organization/organization.routes.js";
import { appointmentRouter } from "./modules/appointment/appointment.routes.js";
import { discoveryRouter } from "./modules/discovery/discovery.routes.js";
import { medicalRouter } from "./modules/medical/medical.routes.js";
import { notificationRouter } from "./modules/notification/notification.routes.js";
import { paymentRouter } from "./modules/payment/payment.routes.js";
import { rateRouter } from "./modules/rate/rate.routes.js";
import { serviceRouter } from "./modules/service/service.routes.js";
import { adminRouter } from "./modules/admin/admin.routes.js";

// موديول الشات والفيديو
import { setupChatSocket } from "./modules/chat/chat.socket.js";
import { videoRouter } from "./modules/video/video.routes.js";
import { RecordingRetentionService } from "./services/recording-retention.service.js";

const app = express();
// Configure the trusted reverse-proxy hop count for correct client IP detection.
// Set TRUST_PROXY_HOPS=0 when the server is not behind a reverse proxy.
const trustProxyHops = Number(process.env.TRUST_PROXY_HOPS ?? 1);
if (Number.isInteger(trustProxyHops) && trustProxyHops >= 0) {
  app.set("trust proxy", trustProxyHops);
}
const server = http.createServer(app);

const PORT = Number(process.env.PORT) || 3000;

// ---------- Global middleware ----------
app.use(helmet());

// Must be declared before Socket.IO and CORS middleware use it.
const allowedOrigins = (process.env.CORS_ORIGINS || "")
  .split(",")
  .map((s) => s.trim())
  .filter(Boolean);

// تهيئة Socket.io وربطه بالـ server مع نفس سياسة الـ CORS
const io = new Server(server, {
  cors: {
    origin: (origin, callback) => {
      if (!origin) return callback(null, true);
      if (allowedOrigins.length === 0) {
        if (process.env.NODE_ENV !== "production") return callback(null, true);
        return callback(new Error("CORS origin not allowed"));
      }
      if (allowedOrigins.includes(origin)) return callback(null, true);
      return callback(new Error("CORS origin not allowed"));
    },
    methods: ["GET", "POST"],
    credentials: true,
  },
});

// تشغيل إعدادات السوكيت للشات
setupChatSocket(io);

app.use(
  cors({
    origin: (origin, callback) => {
      if (!origin) return callback(null, true);
      if (allowedOrigins.length === 0) {
        if (process.env.NODE_ENV !== "production") return callback(null, true);
        return callback(new Error("CORS origin not allowed"));
      }
      if (allowedOrigins.includes(origin)) return callback(null, true);
      return callback(new Error("CORS origin not allowed"));
    },
    credentials: true,
  }),
);

// LiveKit sends application/webhook+json; keep its exact raw payload for signature verification.
app.use(
  "/api/v1/video/webhook/livekit",
  express.text({ type: "application/webhook+json", limit: "1mb" }),
);
app.use(
  express.json({
    limit: "10mb",
    verify: (req: any, _res, buffer) => {
      req.rawBody = buffer.toString("utf8");
    },
  }),
);
app.use(express.urlencoded({ extended: true, limit: "10mb" }));

// ---------- Health check ----------
app.get("/health", (_req, res) => {
  res.json({
    status: "ok",
    service: "medreach-api",
    timestamp: new Date().toISOString(),
  });
});

// ---------- Test Email Route ----------
if (process.env.NODE_ENV !== "production") {
  app.get("/api/v1/test-email", async (req, res) => {
    try {
      const testEmail = (req.query.email as string) || "test@example.com";
      await EmailService.sendVerificationEmail(testEmail, "sample-token-12345");
      res.json({
        success: true,
        message: `Test email sent successfully to ${testEmail}!`,
      });
    } catch (error: any) {
      console.error("Email test failed:", error);
      res.status(500).json({ success: false, error: error.message });
    }
  });
}

// ---------- Routes ----------
app.use("/api/v1/auth", authRouter);
app.use("/api/v1/users", userRouter);
app.use("/api/v1/patients", patientRouter);
app.use("/api/v1/providers", providerRouter);
app.use("/api/v1/organizations", organizationRouter);
app.use("/api/v1/appointments", appointmentRouter);
app.use("/api/v1/discovery", discoveryRouter);
app.use("/api/v1/medical", medicalRouter);
app.use("/api/v1/notifications", notificationRouter);
app.use("/api/v1/payments", paymentRouter);
app.use("/api/v1/rates", rateRouter);
app.use("/api/v1/services", serviceRouter);
app.use("/api/v1/admin", adminRouter);
app.use("/api/v1/video", videoRouter);

// ---------- 404 ----------
app.use((_req, res) => {
  res.status(404).json({
    success: false,
    message: "Route not found",
    code: "NOT_FOUND",
  });
});

// ---------- Global error handler ----------
app.use(globalErrorHandler);

// ---------- Start Server (باستخدام server.listen بدلاً من app.listen) ----------
const startServer = async () => {
  try {
    await connectDB();
    server.listen(PORT, "0.0.0.0", () => {
      setInterval(
        () => {
          RecordingRetentionService.cleanupExpired().catch((error) =>
            console.error("Recording retention cleanup failed:", error),
          );
        },
        60 * 60 * 1000,
      ).unref();
      RecordingRetentionService.cleanupExpired().catch((error) =>
        console.error("Initial recording retention cleanup failed:", error),
      );
      console.log(`🚀 MedReach API server is running on port ${PORT}`);
      console.log(`   Environment: ${process.env.NODE_ENV ?? "development"}`);
      console.log(`   Routes mounted:`);
      console.log(`     /api/v1/auth`);
      console.log(`     /api/v1/users`);
      console.log(`     /api/v1/patients`);
      console.log(`     /api/v1/providers`);
      console.log(`     /api/v1/organizations`);
      console.log(`     /api/v1/appointments`);
      console.log(`     /api/v1/discovery`);
      console.log(`     /api/v1/medical`);
      console.log(`     /api/v1/notifications`);
      console.log(`     /api/v1/payments`);
      console.log(`     /api/v1/rates`);
      console.log(`     /api/v1/services`);
      console.log(`     /api/v1/admin`);
      console.log(`     /api/v1/video`);
    });
  } catch (error) {
    console.error("Failed to start server:", error);
    process.exit(1);
  }
};

startServer();
