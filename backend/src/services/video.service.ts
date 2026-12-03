import {
  AccessToken,
  EgressClient,
  RoomServiceClient,
  EncodedFileOutput,
  EncodedFileType,
  S3Upload,
} from "livekit-server-sdk";
import { StorageService } from "./storage.service.js";

export class VideoService {
  static async generateRoomToken(
    roomName: string,
    participantIdentity: string,
    participantName: string,
  ) {
    const apiKey = process.env.LIVEKIT_API_KEY;
    const apiSecret = process.env.LIVEKIT_API_SECRET;
    const wsUrl = process.env.LIVEKIT_URL;

    if (!apiKey || !apiSecret || !wsUrl) {
      throw {
        status: 503,
        message: "Video service is not configured (missing LiveKit env vars)",
        code: "VIDEO_NOT_CONFIGURED",
      };
    }

    const at = new AccessToken(apiKey, apiSecret, {
      identity: participantIdentity,
      name: participantName,
      ttl: process.env.LIVEKIT_TOKEN_TTL || "20m",
    });

    at.addGrant({
      roomJoin: true,
      room: roomName,
      canPublish: true,
      canSubscribe: true,
    });

    return {
      token: await at.toJwt(),
      wsUrl,
      roomName,
    };
  }

  /**
   * بدء التسجيل السحابي ورفعه مباشرة على Supabase Storage عبر S3
   */
  static async startRoomRecording(
    roomName: string,
    appointmentId: string | number,
    requiredParticipantIds: string[],
  ) {
    const apiKey = process.env.LIVEKIT_API_KEY;
    const apiSecret = process.env.LIVEKIT_API_SECRET;
    const wsUrl = process.env.LIVEKIT_URL;

    if (
      !apiKey || !apiSecret || !wsUrl ||
      !process.env.SUPABASE_S3_ACCESS_KEY ||
      !process.env.SUPABASE_S3_SECRET_KEY ||
      !process.env.SUPABASE_S3_ENDPOINT
    ) {
      throw { status: 503, message: "LiveKit recording storage is not configured", code: "RECORDING_NOT_CONFIGURED" };
    }

    await StorageService.ensurePrivateRecordingBucket();
    const httpUrl = wsUrl.replace(/^wss:/, "https:").replace(/^ws:/, "http:");
    const roomService = new RoomServiceClient(httpUrl, apiKey, apiSecret);
    const participants = await roomService.listParticipants(roomName);
    const connectedIdentities = new Set(participants.map((participant) => participant.identity));
    const missingParticipants = requiredParticipantIds.filter((identity) => !connectedIdentities.has(identity));
    if (missingParticipants.length > 0) {
      throw { status: 409, message: "Both patient and provider must be connected to the video room before recording starts", code: "ROOM_PARTICIPANTS_NOT_READY" };
    }
    const egressClient = new EgressClient(httpUrl, apiKey, apiSecret);

    const filepath = `appointment_${appointmentId}/${Date.now()}.mp4`;
    const fileOutput = new EncodedFileOutput({
      fileType: EncodedFileType.MP4,
      filepath,
      output: {
        case: "s3",
        value: new S3Upload({
          accessKey: process.env.SUPABASE_S3_ACCESS_KEY!,
          secret: process.env.SUPABASE_S3_SECRET_KEY!,
          region: process.env.SUPABASE_S3_REGION || "eu-west-1",
          endpoint: process.env.SUPABASE_S3_ENDPOINT!,
          bucket: process.env.SUPABASE_RECORDINGS_BUCKET || "recordings",
          forcePathStyle: true,
        }),
      },
    });

    try {
      const info = await egressClient.startRoomCompositeEgress(roomName, {
        file: fileOutput,
      });
      return { egressId: info.egressId, filepath };
    } catch (error) {
      console.error("[LiveKit Egress] Failed to start recording:", error);
      throw { status: 503, message: "LiveKit could not start the required recording", code: "RECORDING_START_FAILED" };
    }
  }

  static async stopRoomRecording(egressId: string): Promise<void> {
    const apiKey = process.env.LIVEKIT_API_KEY;
    const apiSecret = process.env.LIVEKIT_API_SECRET;
    const wsUrl = process.env.LIVEKIT_URL;
    if (!apiKey || !apiSecret || !wsUrl) {
      throw new Error("LiveKit credentials are not configured; cannot stop orphaned Egress");
    }
    const httpUrl = wsUrl.replace(/^wss:/, "https:").replace(/^ws:/, "http:");
    const egressClient = new EgressClient(httpUrl, apiKey, apiSecret);
    await egressClient.stopEgress(egressId);
  }

}
