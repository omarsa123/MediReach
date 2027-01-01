import { supabaseAdmin } from "../config/subabase.js";

type UploadKind =
  | "profile"
  | "medical-document"
  | "recording"
  | "organization-license"
  | "organization-document";

const BUCKETS: Record<UploadKind, string> = {
  profile: process.env.SUPABASE_STORAGE_BUCKET || "profile-images",
  "medical-document":
    process.env.SUPABASE_MEDICAL_DOCS_BUCKET || "medical-documents",
  recording: process.env.SUPABASE_RECORDINGS_BUCKET || "recordings",
  "organization-license":
    process.env.SUPABASE_ORG_LICENSES_BUCKET || "organization-licenses",
  "organization-document":
    process.env.SUPABASE_ORG_DOCS_BUCKET || "org-documents",
};

export class StorageService {
  static async ensurePrivateRecordingBucket(): Promise<void> {
    const bucket = BUCKETS.recording;
    const { data, error } = await supabaseAdmin.storage.getBucket(bucket);
    if (error || !data) {
      const { error: createError } = await supabaseAdmin.storage.createBucket(bucket, { public: false });
      if (createError && !createError.message.toLowerCase().includes("already exists")) {
        throw new Error(`Unable to create private recording bucket: ${createError.message}`);
      }
      return;
    }
    if (data.public) {
      const { error: updateError } = await supabaseAdmin.storage.updateBucket(bucket, { public: false });
      if (updateError) throw new Error(`Unable to make recording bucket private: ${updateError.message}`);
    }
  }

  static async deleteRecording(storagePath: string): Promise<void> {
    if (!storagePath || storagePath.startsWith("/") || storagePath.includes("..") || /^https?:\/\//i.test(storagePath)) {
      throw new Error("Invalid recording storage path");
    }
    const { error } = await supabaseAdmin.storage.from(BUCKETS.recording).remove([storagePath]);
    if (error) throw new Error(`Recording deletion failed: ${error.message}`);
  }

  private static async ensureBucket(
    bucket: string,
    isPublic: boolean,
  ): Promise<void> {
    const { data, error } = await supabaseAdmin.storage.getBucket(bucket);
    if (error || !data) {
      const { error: createError } = await supabaseAdmin.storage.createBucket(
        bucket,
        { public: isPublic },
      );
      if (createError && !createError.message.includes("already exists")) {
        console.error("[StorageService] Bucket creation error:", createError);
        throw {
          status: 502,
          message: `Storage bucket error: ${createError.message}`,
          code: "STORAGE_BUCKET_ERROR",
        };
      }
    }
  }

  static async uploadProfileImage(
    image: unknown,
    userId: string,
  ): Promise<string | null> {
    if (!image) return null;

    if (typeof image !== "string") {
      throw {
        status: 400,
        message: "profileImageBase64 must be a base64 string",
        code: "INVALID_IMAGE",
      };
    }

    const cleaned = image.trim();
    const match = cleaned.match(
      /^data:(image\/(?:jpeg|jpg|png|webp));base64,([\s\S]+)$/i,
    );
    if (!match) {
      throw {
        status: 400,
        message: "Unsupported image format. Use JPG, JPEG, PNG or WEBP.",
        code: "INVALID_IMAGE_FORMAT",
      };
    }

    const rawMime = match[1].toLowerCase();
    const mime = rawMime === "image/jpg" ? "image/jpeg" : rawMime;
    const base64Data = match[2].replace(/\s+/g, "");
    const buffer = Buffer.from(base64Data, "base64");

    if (!buffer.length || buffer.length > 5 * 1024 * 1024) {
      throw {
        status: 400,
        message: "Image must be smaller than 5 MB",
        code: "IMAGE_SIZE_INVALID",
      };
    }

    const ext = mime === "image/jpeg" ? "jpg" : mime.split("/")[1];
    const bucket = BUCKETS.profile;

    await this.ensureBucket(bucket, true);

    const path = `${userId}/${Date.now()}.${ext}`;
    const { data, error } = await supabaseAdmin.storage
      .from(bucket)
      .upload(path, buffer, {
        contentType: mime,
        upsert: true,
        cacheControl: "3600",
      });

    if (error || !data) {
      throw {
        status: 502,
        message: error?.message || "Image upload failed",
        code: "IMAGE_UPLOAD_FAILED",
      };
    }

    const { data: publicData } = supabaseAdmin.storage
      .from(bucket)
      .getPublicUrl(data.path);

    return publicData.publicUrl;
  }

  /**
   * رفع مستند طبي بشكل آمن (Private Bucket) وإرجاع مسار التخزين (Storage Path) بدلاً من الرابط العام
   */
  static async uploadMedicalFile(options: {
    base64Data: string;
    ownerId: string;
    kind: "medical-document" | "recording";
    fileName?: string;
    maxSizeMb?: number;
  }): Promise<string> {
    const { base64Data, ownerId, kind, fileName, maxSizeMb = 50 } = options;

    if (!base64Data || typeof base64Data !== "string") {
      throw {
        status: 400,
        message: "fileBase64 is required",
        code: "MISSING_FILE",
      };
    }

    const match = base64Data.match(/^data:([^;]+);base64,([A-Za-z0-9+/=]+)$/);
    if (!match) {
      throw {
        status: 400,
        message: "Invalid base64 data URL format",
        code: "INVALID_FILE_FORMAT",
      };
    }

    const mime = match[1];
    const buffer = Buffer.from(match[2], "base64");
    const maxBytes = maxSizeMb * 1024 * 1024;

    if (!buffer.length || buffer.length > maxBytes) {
      throw {
        status: 400,
        message: `File must be smaller than ${maxSizeMb} MB`,
        code: "FILE_SIZE_INVALID",
      };
    }

    const allowedDocs = [
      "application/pdf",
      "image/jpeg",
      "image/png",
      "image/webp",
      "application/msword",
      "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
    ];
    const allowedRecordings = [
      "video/mp4",
      "video/webm",
      "audio/mpeg",
      "audio/mp4",
      "audio/wav",
      "audio/webm",
    ];

    const allowed = kind === "recording" ? allowedRecordings : allowedDocs;
    if (!allowed.includes(mime)) {
      throw {
        status: 400,
        message: `Unsupported file type: ${mime}`,
        code: "UNSUPPORTED_FILE_TYPE",
      };
    }

    const extFromName = fileName?.split(".").pop()?.toLowerCase();
    const extFromMime = mime.split("/")[1]?.replace("mpeg", "mp3") || "bin";
    const ext = extFromName || extFromMime;

    const bucket = BUCKETS[kind];
    // اجعل البكيت الخاصة بالمستندات الطبية غير عامة (Private) للأمان
    await this.ensureBucket(bucket, false);

    const safeName = (fileName || "file").replace(/[^a-zA-Z0-9._-]/g, "_");
    const path = `${ownerId}/${Date.now()}_${safeName}`;

    const { data, error } = await supabaseAdmin.storage
      .from(bucket)
      .upload(path, buffer, {
        contentType: mime,
        upsert: false,
        cacheControl: "3600",
      });

    if (error || !data) {
      throw {
        status: 502,
        message: error?.message || "File upload failed",
        code: "FILE_UPLOAD_FAILED",
      };
    }

    // نرجع الـ path فقط لتخزينه في جدول قاعدة البيانات بأمان
    return data.path;
  }

  /**
   * توليد Signed URL مؤقت لتحميل أو معاينة المستند الطبي
   */
  static async createMedicalDocumentDownloadUrl(
    storagePath: string,
    expiresInSeconds = 3600,
  ): Promise<string> {
    const bucket = BUCKETS["medical-document"];
    const { data, error } = await supabaseAdmin.storage
      .from(bucket)
      .createSignedUrl(storagePath, expiresInSeconds);

    if (error || !data?.signedUrl) {
      throw {
        status: 502,
        message:
          error?.message || "Failed to create medical document download URL",
        code: "MEDICAL_DOC_DOWNLOAD_URL_FAILED",
      };
    }

    return data.signedUrl;
  }

  static async uploadOrganizationLicense(
    base64Data: unknown,
    organizationId: string,
  ): Promise<string> {
    if (!base64Data || typeof base64Data !== "string") {
      throw {
        status: 400,
        message: "licenseDocumentBase64 is required",
        code: "LICENSE_DOCUMENT_REQUIRED",
      };
    }

    const match = base64Data.match(
      /^data:(application\/pdf|image\/(?:jpeg|png));base64,([A-Za-z0-9+/=]+)$/,
    );
    if (!match) {
      throw {
        status: 400,
        message: "License must be a PDF, JPG, or PNG base64 data URL.",
        code: "INVALID_LICENSE_FORMAT",
      };
    }

    const mime = match[1];
    const buffer = Buffer.from(match[2], "base64");
    if (!buffer.length || buffer.length > 8 * 1024 * 1024) {
      throw {
        status: 400,
        message: "License document must be smaller than 8 MB",
        code: "LICENSE_SIZE_INVALID",
      };
    }

    const ext =
      mime === "application/pdf"
        ? "pdf"
        : mime === "image/jpeg"
          ? "jpg"
          : "png";
    const bucket = BUCKETS["organization-license"];
    await this.ensureBucket(bucket, true);

    const path = `${organizationId}/${Date.now()}.${ext}`;
    const { data, error } = await supabaseAdmin.storage
      .from(bucket)
      .upload(path, buffer, {
        contentType: mime,
        upsert: true,
        cacheControl: "3600",
      });

    if (error || !data) {
      throw {
        status: 502,
        message: error?.message || "License upload failed",
        code: "LICENSE_UPLOAD_FAILED",
      };
    }

    const { data: publicData } = supabaseAdmin.storage
      .from(bucket)
      .getPublicUrl(data.path);

    return publicData.publicUrl;
  }

  static async createRecordingUploadUrl(options: {
    providerId: string;
    appointmentId: string | number;
    fileName: string;
    contentType: string;
  }): Promise<{ signedUrl: string; token: string; path: string }> {
    const safeName = options.fileName.replace(/[^a-zA-Z0-9._-]/g, "_");
    const path = `${options.providerId}/${options.appointmentId}/${Date.now()}_${safeName}`;
    const bucket = BUCKETS.recording;

    await this.ensureBucket(bucket, false);

    const { data, error } = await supabaseAdmin.storage
      .from(bucket)
      .createSignedUploadUrl(path);

    if (error || !data) {
      throw {
        status: 502,
        message: error?.message || "Failed to create recording upload URL",
        code: "RECORDING_UPLOAD_URL_FAILED",
      };
    }

    return {
      signedUrl: data.signedUrl,
      token: data.token,
      path: data.path,
    };
  }

  static async createRecordingDownloadUrl(
    storagePath: string,
    expiresInSeconds = 3600,
  ): Promise<string> {
    const bucket = BUCKETS.recording;
    const { data, error } = await supabaseAdmin.storage
      .from(bucket)
      .createSignedUrl(storagePath, expiresInSeconds);

    if (error || !data?.signedUrl) {
      throw {
        status: 502,
        message: error?.message || "Failed to create recording playback URL",
        code: "RECORDING_DOWNLOAD_URL_FAILED",
      };
    }

    return data.signedUrl;
  }
}
