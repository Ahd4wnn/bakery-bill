import { Router } from "express";
import { Role } from "@prisma/client";
import { requireAuth, requireRole, blockIfSubscriptionLocked } from "../middleware/auth.middleware";
import { asyncHandler } from "../utils/asyncHandler";
import { uploadProductImage } from "../middleware/upload.middleware";
import {
  getProduct,
  listProducts,
  createProduct,
  bulkCreateProducts,
  updateProduct,
  setProductActive,
  adjustStock,
  deleteProduct,
} from "../controllers/product.controller";

export const productRouter = Router();

const staffOnly = requireRole(Role.ADMIN, Role.OWNER, Role.PRODUCTION_STAFF, Role.SALESPERSON);
const managersOnly = requireRole(Role.ADMIN, Role.OWNER, Role.PRODUCTION_STAFF);
// Salesperson can create (quick-add a new item mid-sale) but not edit/deactivate/delete
// the catalog -- that stays a managers-only responsibility.
const createAllowed = staffOnly;

productRouter.use(requireAuth, staffOnly);

productRouter.get("/", asyncHandler(listProducts));
productRouter.get("/:id", asyncHandler(getProduct));
productRouter.post("/bulk", managersOnly, blockIfSubscriptionLocked, asyncHandler(bulkCreateProducts));
productRouter.post("/", createAllowed, blockIfSubscriptionLocked, uploadProductImage.single("image"), asyncHandler(createProduct));
productRouter.patch("/:id", managersOnly, blockIfSubscriptionLocked, uploadProductImage.single("image"), asyncHandler(updateProduct));
productRouter.patch("/:id/active", managersOnly, blockIfSubscriptionLocked, asyncHandler(setProductActive));
productRouter.patch("/:id/adjust-stock", staffOnly, blockIfSubscriptionLocked, asyncHandler(adjustStock));
productRouter.delete("/:id", managersOnly, blockIfSubscriptionLocked, asyncHandler(deleteProduct));
