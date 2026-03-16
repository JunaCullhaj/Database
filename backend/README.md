# Backend (Express API)

This folder contains the backend service for the HR Management System. It is a lightweight Express app that connects to a SQL Server database and exposes a REST API for managing users, roles, permissions, and audit logs.

## 💡 Key Features

- JWT authentication using `jsonwebtoken`
- Password hashing with `bcrypt`
- Role-based access control (RBAC) by checking user permissions
- Uses SQL Server stored procedures (e.g., `sp_CreateUser`, `sp_GetUserPermissions`) for secure operations
- Centralized error handling middleware

## 🚀 Run the backend

1. Install dependencies:

```bash
cd backend
npm install
```

2. Copy environment template:

```bash
cp .env.example .env
```

3. Edit `.env` with your database connection details + JWT secret.

4. Start the server:

```bash
npm run dev
```

By default the API will run on `http://localhost:4000`.

## 🧩 API Overview

### Auth
- `POST /api/auth/login` - login and get JWT

### Users (requires auth + permissions)
- `GET /api/users` - list users
- `POST /api/users` - create user (uses `sp_CreateUser`)
- `PUT /api/users/:id` - update user (uses `sp_UpdateUser`)
- `DELETE /api/users/:id` - soft delete user (uses `sp_DeleteUser`)

### Roles
- `GET /api/roles`
- `POST /api/roles`

### Permissions
- `GET /api/permissions`

### Audit Logs
- `GET /api/logs`

## 🛡️ Security Notes

- All protected routes require a JWT signed with `JWT_SECRET`.
- Permission checks are enforced via `requirePermission()` middleware.
- Sensitive operations are executed via stored procedures in the database.
- Audit log table records important actions for accountability.
