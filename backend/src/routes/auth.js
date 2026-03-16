import express from "express";
import { login } from "../controllers/authController.js";

const router = express.Router();

// Authenticate user and return JWT
router.post("/login", login);

export default router;
