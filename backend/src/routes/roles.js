import express from "express";
import { authenticateJWT, requirePermission } from "../middleware/auth.js";
import { createRole, listRoles } from "../controllers/rolesController.js";

const router = express.Router();

router.use(authenticateJWT);

router.get("/", requirePermission("view_roles"), listRoles);
router.post("/", requirePermission("create_role"), createRole);

export default router;
