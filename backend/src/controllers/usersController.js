import bcrypt from "bcrypt";
import { poolPromise } from "../db/db.js";

export async function listUsers(req, res, next) {
  try {
    const pool = await poolPromise;
    const result = await pool.request().query("SELECT * FROM vw_UsersPublic ORDER BY username");
    return res.json({ users: result.recordset });
  } catch (error) {
    next(error);
  }
}

export async function createUser(req, res, next) {
  try {
    const { username, email, password, first_name, last_name } = req.body;
    if (!username || !email || !password) {
      return res.status(400).json({ error: { message: "username, email and password are required" } });
    }

    const passwordHash = await bcrypt.hash(password, 12);

    const pool = await poolPromise;
    const result = await pool
      .request()
      .input("username", username)
      .input("email", email)
      .input("password_hash", passwordHash)
      .input("first_name", first_name)
      .input("last_name", last_name)
      .input("created_by", req.user?.id || null)
      .execute("sp_CreateUser");

    return res.status(201).json({ result: result.recordset?.[0] || null });
  } catch (error) {
    next(error);
  }
}

export async function updateUser(req, res, next) {
  try {
    const userId = parseInt(req.params.id, 10);
    if (Number.isNaN(userId)) {
      return res.status(400).json({ error: { message: "Invalid user ID" } });
    }

    const { email, first_name, last_name, is_active } = req.body;
    const pool = await poolPromise;
    const result = await pool
      .request()
      .input("user_id", userId)
      .input("email", email)
      .input("first_name", first_name)
      .input("last_name", last_name)
      .input("is_active", is_active)
      .input("updated_by", req.user?.id || null)
      .execute("sp_UpdateUser");

    return res.json({ result: result.recordset?.[0] || null });
  } catch (error) {
    next(error);
  }
}

export async function deleteUser(req, res, next) {
  try {
    const userId = parseInt(req.params.id, 10);
    if (Number.isNaN(userId)) {
      return res.status(400).json({ error: { message: "Invalid user ID" } });
    }

    const { hard_delete = false } = req.query;
    const pool = await poolPromise;
    const result = await pool
      .request()
      .input("user_id", userId)
      .input("deleted_by", req.user?.id || null)
      .input("hard_delete", hard_delete ? 1 : 0)
      .execute("sp_DeleteUser");

    return res.json({ result: result.recordset?.[0] || null });
  } catch (error) {
    next(error);
  }
}
