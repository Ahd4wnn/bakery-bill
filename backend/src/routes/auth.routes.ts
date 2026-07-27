import { Router } from "express";
import { requireAuth } from "../middleware/auth.middleware";
import { asyncHandler } from "../utils/asyncHandler";
import { login, register, googleAuth, refresh, me } from "../controllers/auth.controller";

export const authRouter = Router();

authRouter.post("/login", asyncHandler(login));
authRouter.post("/register", asyncHandler(register));
authRouter.post("/google", asyncHandler(googleAuth));
authRouter.post("/refresh", asyncHandler(refresh));
authRouter.get("/me", requireAuth, asyncHandler(me));
