import { Server, Socket } from "socket.io";
import jwt from "jsonwebtoken";
import dayjs from "dayjs";
import utc from "dayjs/plugin/utc.js";
import timezone from "dayjs/plugin/timezone.js";
import { ChatModel } from "./chat.model.js";

dayjs.extend(utc);
dayjs.extend(timezone);

/**
 * إعدادات نافذة الشات من البيئة
 * CHAT_POST_END_MINUTES: كم دقيقة يبقى الشات مفتوح بعد انتهاء الموعد (افتراضي 1440 = 24 ساعة)
 *
 * ملاحظة: الشات يُفتح بمجرد تأكيد الموعد (Confirmed) ولا يُقيَّد بوقت pre-start.
 * نافذة الفيديو منفصلة وتستخدم VIDEO_PRE_START_MINUTES (افتراضي 10 دقائق).
 */
const CHAT_POST_END_MINUTES = Number(process.env.CHAT_POST_END_MINUTES) || 1440;

function getJwtSecret(): string {
  const secret = process.env.JWT_SECRET;
  if (!secret) {
    throw new Error("FATAL: JWT_SECRET is missing");
  }
  return secret;
}

// دالة تحليل وتفسير وقت الموعد حصرياً بتوقيت مصر
function parseAppointmentDateTime(dateVal: any, timeVal: string) {
  let dateStr: string;
  if (dateVal instanceof Date) {
    dateStr = dateVal.toISOString().split("T")[0];
  } else {
    dateStr = String(dateVal).split("T")[0];
  }
  const time = String(timeVal || "00:00:00").slice(0, 8);
  return dayjs.tz(`${dateStr} ${time}`, "YYYY-MM-DD HH:mm:ss", "Africa/Cairo");
}

/**
 * هل نافذة الشات مفتوحة حالياً لهذا الحجز؟
 */
function isChatWindowOpen(appointment: {
  status: string;
  appointmentDate: any;
  startTime: string;
  endTime: string;
}): { open: boolean; reason?: string } {
  const status = String(appointment.status || "").toLowerCase();
  const allowedStatuses = ["confirmed", "inprogress", "completed"];

  if (!allowedStatuses.includes(status)) {
    return {
      open: false,
      reason: `Chat is not available for appointment status: ${status}`,
    };
  }

  // الوقت الحالي بتوقيت مصر حصرياً
  const now = dayjs().tz("Africa/Cairo");
  const endDt = parseAppointmentDateTime(
    appointment.appointmentDate,
    appointment.endTime,
  );

  // The provider may open the chat as soon as the booking is confirmed.
  // Provider can open chat as soon as the appointment is confirmed.
  const windowEnd = endDt.add(CHAT_POST_END_MINUTES, "minute");

  if (now.isAfter(windowEnd)) {
    return {
      open: false,
      reason: `Chat window closed ${CHAT_POST_END_MINUTES} minutes after the appointment ended`,
    };
  }

  return { open: true };
}

export function setupChatSocket(io: Server) {
  // Expired chat cleanup is server-side; it does not depend on a user reopening the chat.
  setInterval(() => {
    ChatModel.cleanupExpiredChats().catch((error) => console.error("Chat cleanup failed:", error));
  }, 60_000).unref();
  // 1. مصادقة الـ Socket عبر JWT
  io.use((socket: Socket, next) => {
    const token =
      socket.handshake.auth?.token ||
      socket.handshake.headers?.authorization?.split(" ")[1];

    if (!token) {
      return next(new Error("Authentication error: Token missing"));
    }

    try {
      const decoded = jwt.verify(token, getJwtSecret()) as { userId: string; type?: string };
      if (!decoded.userId || decoded.type === "refresh") {
        return next(new Error("Authentication error: Access token required"));
      }
      (socket as any).userId = decoded.userId;
      next();
    } catch {
      next(new Error("Authentication error: Invalid token"));
    }
  });

  // 2. إدارة الاتصالات
  io.on("connection", (socket: Socket) => {
    const userId = (socket as any).userId as string;
    console.log(`🔌 Chat user connected: ${userId}`);

    /**
     * الانضمام لغرفة الحجز
     * - المزود (الدكتور) يقدر يفتح الغرفة داخل النافذة الزمنية
     * - المريض يقدر يدخل فقط بعد ما الدكتور يفتح الشات (أو يكون أرسل رسالة)
     */
    socket.on("join_appointment", async ({ appointmentId }) => {
      try {
        if (!appointmentId) {
          socket.emit("error", {
            message: "appointmentId is required",
            code: "MISSING_APPOINTMENT",
          });
          return;
        }

        const appointment =
          await ChatModel.getAppointmentChatContext(appointmentId);
        if (!appointment) {
          socket.emit("error", {
            message: "Appointment not found",
            code: "NOT_FOUND",
          });
          return;
        }

        const isPatient = appointment.patientId === userId;
        const isProvider = appointment.providerId === userId;

        if (!isPatient && !isProvider) {
          socket.emit("error", {
            message: "Access denied to this appointment chat",
            code: "FORBIDDEN",
          });
          return;
        }

        // التحقق من نافذة الوقت
        const window = isChatWindowOpen(appointment);
        if (!window.open) {
          // بعد انتهاء النافذة: امسح الرسائل وأغلق
          if (window.reason?.includes("closed")) {
            await ChatModel.deleteByAppointment(appointmentId);
          }
          socket.emit("error", {
            message: window.reason || "Chat window is closed",
            code: "CHAT_WINDOW_CLOSED",
          });
          return;
        }

        const roomName = `appointment_${appointmentId}`;

        // Provider explicitly opens the chat by joining. Patient can join only afterward.
        if (isProvider) {
          await ChatModel.openChatSession(appointmentId, appointment.providerId);
        }
        if (isPatient) {
          const providerOpened = await ChatModel.isChatOpened(appointmentId);

          if (!providerOpened) {
            socket.emit("error", {
              message: "Waiting for the doctor to open the chat",
              code: "WAITING_FOR_PROVIDER",
            });
            return;
          }
        }

        socket.join(roomName);
        (socket as any).currentAppointmentId = appointmentId;
        console.log(
          `User ${userId} joined chat room: ${roomName} (role: ${isProvider ? "provider" : "patient"})`,
        );

        const history = await ChatModel.getMessagesByAppointment(appointmentId);
        socket.emit("chat_history", history);

        // إعلام الطرف الآخر أن شخصاً انضم
        socket.to(roomName).emit("user_joined", {
          userId,
          role: isProvider ? "provider" : "patient",
        });
      } catch (dbErr) {
        console.error("Socket join error:", dbErr);
        socket.emit("error", {
          message: "Internal server error",
          code: "INTERNAL",
        });
      }
    });

    /**
     * إرسال رسالة
     * - يجب أن يكون المستخدم داخل الغرفة
     * - المريض لا يرسل إلا بعد فتح الدكتور
     * - النافذة الزمنية يجب أن تكون مفتوحة
     */
    socket.on("send_message", async ({ appointmentId, message }) => {
      try {
        if (!appointmentId || !message || !String(message).trim()) {
          socket.emit("error", {
            message: "Invalid message payload",
            code: "INVALID_PAYLOAD",
          });
          return;
        }

        const appointment =
          await ChatModel.getAppointmentChatContext(appointmentId);
        if (!appointment) {
          socket.emit("error", {
            message: "Appointment not found",
            code: "NOT_FOUND",
          });
          return;
        }

        const isPatient = appointment.patientId === userId;
        const isProvider = appointment.providerId === userId;

        if (!isPatient && !isProvider) {
          socket.emit("error", { message: "Access denied", code: "FORBIDDEN" });
          return;
        }

        const window = isChatWindowOpen(appointment);
        if (!window.open) {
          if (window.reason?.includes("closed")) {
            await ChatModel.deleteByAppointment(appointmentId);
          }
          socket.emit("error", {
            message: window.reason || "Chat window is closed",
            code: "CHAT_WINDOW_CLOSED",
          });
          return;
        }

        // Patient cannot send until provider explicitly opens the chat.
        if (isPatient) {
          const providerOpened = await ChatModel.isChatOpened(appointmentId);

          if (!providerOpened) {
            socket.emit("error", {
              message: "Waiting for the doctor to open the chat",
              code: "WAITING_FOR_PROVIDER",
            });
            return;
          }
        }

        // تأكد أن المستخدم فعلاً في الغرفة
        const roomName = `appointment_${appointmentId}`;
        if (!socket.rooms.has(roomName)) {
          socket.emit("error", {
            message: "You must join the chat room first",
            code: "NOT_IN_ROOM",
          });
          return;
        }

        const savedMessage = await ChatModel.saveMessage({
          appointmentId: Number(appointmentId),
          senderId: userId,
          message: String(message),
        });

        io.to(roomName).emit("receive_message", savedMessage);
      } catch (err) {
        console.error("Send message error:", err);
        socket.emit("error", {
          message: "Failed to send message",
          code: "SEND_FAILED",
        });
      }
    });

    socket.on("disconnect", () => {
      console.log(`🔌 Chat user disconnected: ${userId}`);
    });
  });
}
