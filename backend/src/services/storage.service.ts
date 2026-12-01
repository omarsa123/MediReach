import { supabaseAdmin } from "../config/subabase.js";

export class StorageService {
  private static async ensurePublicBucket(bucket: string): Promise<void> {
    const { data, error } = await supabaseAdmin.storage.getBucket(bucket);
    if (error || !data) {
      const { error: createError } = await supabaseAdmin.storage.createBucket(
        bucket,
        { public: true },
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
    const bucket = process.env.SUPABASE_STORAGE_BUCKET || "profile-images";

    await this.ensurePublicBucket(bucket);

    const path = `${userId}/${Date.now()}.${ext}`;
    const { data, error } = await supabaseAdmin.storage
      .from(bucket)
      .upload(path, buffer, {
        contentType: mime,
        upsert: true,
        cacheControl: "3600",
      });

    if (error || !data) {
      console.error("[StorageService] Upload failed:", error);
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
}