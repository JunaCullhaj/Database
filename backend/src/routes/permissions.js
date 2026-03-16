import express from "express";
import { authenticateJWT, requirePermission } from "../middleware/auth.js";
import { listPermissions } from "../controllers/permissionsController.js";

const router = express.Router();

router.use(authenticateJWT);
router.get("/", requirePermission("view_permissions"), listPermissions);

export default router;
