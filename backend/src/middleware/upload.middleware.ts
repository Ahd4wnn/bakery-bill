import multer from "multer";
import path from "path";
import { randomUUID } from "crypto";
import { env } from "../config/env";

const storage = multer.diskStorage({
  destination: path.join(env.uploadsDir, "products"),
  filename: (_req, file, cb) => {
    cb(null, `${randomUUID()}${path.extname(file.originalname)}`);
  },
});

export const uploadProductImage = multer({
  storage,
  limits: { fileSize: 5 * 1024 * 1024 },
  fileFilter: (_req, file, cb) => {
    cb(null, file.mimetype.startsWith("image/"));
  },
});
