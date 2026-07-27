import { Router } from "express";
import { requireAuth } from "../middleware/auth.middleware";
import { asyncHandler } from "../utils/asyncHandler";
import { chat } from "../controllers/support.controller";

export const supportRouter = Router();

supportRouter.post("/chat", requireAuth, asyncHandler(chat));
