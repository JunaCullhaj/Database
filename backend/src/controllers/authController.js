import bcrypt from "bcrypt";
import jwt from "jsonwebtoken";
import { poolPromise } from "../db/db.js";

function generateToken(payload) {
  const secret = process.env.JWT_SECRET;
  const expiresIn = process.env.JWT_EXPIRES_IN || "1h";
  return jwt.sign(payload, secret, { expiresIn });
}

export async function login(req, res, next) {
  try {
    const { username, password } = req.body;
    if (!username || !password) {
      return res.status(400).json({ error: { message: "Username and password are required" } });
    }

    const pool = await poolPromise;
    const result = await pool
      .request()
      .input("username", username)
      .execute("sp_AuthenticateUser");

    const user = result.recordset?.[0];
    if (!user || !user.is_active) {
      return res.status(401).json({ error: { message: "Invalid credentials" } });
    }

    const passwordMatches = await bcrypt.compare(password, user.password_hash);
    if (!passwordMatches) {
      return res.status(401).json({ error: { message: "Invalid credentials" } });
    }

    // Load permissions for the user
    const permsResult = await pool
      .request()
      .input("user_id", user.user_id)
      .execute("sp_GetUserPermissions");

    const permissions = permsResult.recordset?.map((p) => p.permission_name) || [];

    const token = generateToken({
      userId: user.user_id,
      username: user.username,
      permissions,
    });

    return res.json({ token, user: { user_id: user.user_id, username: user.username, email: user.email, first_name: user.first_name, last_name: user.last_name, permissions } });
  } catch (error) {
    next(error);
  }
}
