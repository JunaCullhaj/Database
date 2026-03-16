import { poolPromise } from "../db/db.js";

export async function listLogs(req, res, next) {
  try {
    const { user_id, action_type, limit = 100 } = req.query;
    const pool = await poolPromise;

    // Basic filtering + ordering by timestamp descending
    const request = pool.request();

    let sql = `SELECT TOP (${parseInt(limit, 10) || 100}) * FROM AuditLogs`;
    const whereClauses = [];

    if (user_id) {
      whereClauses.push("user_id = @user_id");
      request.input("user_id", parseInt(user_id, 10));
    }

    if (action_type) {
      whereClauses.push("action_type = @action_type");
      request.input("action_type", action_type);
    }

    if (whereClauses.length) {
      sql += " WHERE " + whereClauses.join(" AND ");
    }

    sql += " ORDER BY timestamp DESC";

    const result = await request.query(sql);
    return res.json({ logs: result.recordset });
  } catch (error) {
    next(error);
  }
}
