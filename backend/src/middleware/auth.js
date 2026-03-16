import jwt from "jsonwebtoken";

export function authenticateJWT(req, res, next) {
  const authHeader = req.headers.authorization;
  if (!authHeader || !authHeader.startsWith("Bearer ")) {
    return res.status(401).json({ error: { message: "Missing Authorization header" } });
  }

  const token = authHeader.split(" ")[1];
  try {
    const payload = jwt.verify(token, process.env.JWT_SECRET);
    req.user = {
      id: payload.userId,
      username: payload.username,
      permissions: payload.permissions || [],
      roles: payload.roles || [],
    };
    next();
  } catch (error) {
    return res.status(401).json({ error: { message: "Invalid or expired token" } });
  }
}

export function requirePermission(permission) {
  return (req, res, next) => {
    const { user } = req;
    if (!user) {
      return res.status(401).json({ error: { message: "Unauthorized" } });
    }
    if (!user.permissions || !user.permissions.includes(permission)) {
      return res.status(403).json({ error: { message: "Forbidden" } });
    }
    next();
  };
}
