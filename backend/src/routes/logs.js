import express from "express";
import { authenticateJWT, requirePermission } from "../middleware/auth.js";
import { listLogs } from "../controllers/logsController.js";

const router = express.Router();

router.use(authenticateJWT);
router.get("/", requirePermission("view_logs"), listLogs);

export default router;
