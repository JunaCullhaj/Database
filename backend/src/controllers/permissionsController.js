import { poolPromise } from "../db/db.js";

export async function listPermissions(req, res, next) {
  try {
    const pool = await poolPromise;
    const result = await pool.request().query("SELECT permission_id, permission_name, description FROM Permissions ORDER BY permission_name");
    return res.json({ permissions: result.recordset });
  } catch (error) {
    next(error);
  }
}
