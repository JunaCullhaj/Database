import { poolPromise } from "../db/db.js";

export async function listRoles(req, res, next) {
  try {
    const pool = await poolPromise;
    const result = await pool.request().query("SELECT role_id, role_name, description FROM Roles ORDER BY role_name");
    return res.json({ roles: result.recordset });
  } catch (error) {
    next(error);
  }
}

export async function createRole(req, res, next) {
  try {
    const { role_name, description } = req.body;
    if (!role_name) {
      return res.status(400).json({ error: { message: "role_name is required" } });
    }

    const pool = await poolPromise;
    const result = await pool
      .request()
      .input("role_name", role_name)
      .input("description", description)
      .input("created_by", req.user?.id || null)
      .execute("sp_CreateRole");

    return res.status(201).json({ result: result.recordset?.[0] || null });
  } catch (error) {
    next(error);
  }
}
