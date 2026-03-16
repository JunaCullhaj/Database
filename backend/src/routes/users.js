import express from "express";
import { authenticateJWT, requirePermission } from "../middleware/auth.js";
import {
  createUser,
  deleteUser,
  listUsers,
  updateUser,
} from "../controllers/usersController.js";

const router = express.Router();

// All user endpoints require authentication
router.use(authenticateJWT);

router.get("/", requirePermission("view_users"), listUsers);
router.post("/", requirePermission("create_user"), createUser);
router.put("/:id", requirePermission("edit_user"), updateUser);
router.delete("/:id", requirePermission("delete_user"), deleteUser);

export default router;
