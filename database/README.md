# HR Management System - Database Documentation

## Overview

This folder contains all SQL Server database scripts for the HR Management System. The scripts are numbered to indicate the correct execution order.

## Execution Order

Run these scripts in SQL Server Management Studio (SSMS) in this order:

1. **01-schema.sql** - Creates tables, relationships, indexes, and triggers
2. **02-seed-data.sql** - Inserts default roles, permissions, and admin user
3. **03-stored-procedures.sql** - Creates secure procedures for all operations
4. **04-security.sql** - Sets up GRANT/REVOKE permissions and database roles
5. **05-views.sql** - Creates views for reporting and data access

## Database Setup Instructions

### 1. Create the Database

```sql
CREATE DATABASE HRManagement;
GO
USE HRManagement;
GO
```

### 2. Run Each Script in Order

Open each `.sql` file in SSMS and execute (F5).

### 3. Create Application Database User

```sql
-- Create a SQL Server login for the application
CREATE LOGIN HRAppLogin WITH PASSWORD = 'YourStrongPassword123!';
GO

-- Create a database user
USE HRManagement;
CREATE USER HRAppUser FROM LOGIN HRAppLogin;
GO

-- Add to the appropriate database role
ALTER ROLE db_hr_admin ADD MEMBER HRAppUser;
GO
```

## Default Credentials

After running the seed data script:

- **Username:** admin
- **Password:** Admin@123

**IMPORTANT:** Change the admin password immediately in production!

## Security Features Explained

### Why Stored Procedures?

**Problem:** Direct SQL queries like `DELETE FROM Users WHERE user_id = '1 OR 1=1'` can be manipulated with SQL injection.

**Solution:** Stored procedures with parameters:
- Parameters are type-checked (e.g., `@user_id INT` won't accept strings)
- SQL Server treats parameters as data, not executable code
- All operations go through validated, controlled procedures

### Why GRANT/REVOKE?

**Principle of Least Privilege:** Users and applications should only have the minimum permissions they need.

```sql
-- Application only needs these permissions
GRANT EXECUTE ON sp_CreateUser TO db_hr_standard;
GRANT SELECT ON vw_UsersWithRoles TO db_hr_standard;

-- Explicitly prevent dangerous operations
DENY DELETE ON AuditLogs TO db_hr_admin;  -- Even admins can't delete logs!
```

### Why Password Hashing?

**Never store plaintext passwords!** If your database is compromised:
- Plaintext: Attacker has all passwords immediately
- Hashed (bcrypt): Attacker would need years to crack each password

```javascript
// In Node.js:
const bcrypt = require('bcrypt');
const hash = await bcrypt.hash('UserPassword', 12); // 12 rounds
const isValid = await bcrypt.compare('UserPassword', hash);
```

### Why Audit Logging?

1. **Accountability:** Know who did what and when
2. **Security:** Detect suspicious activity
3. **Compliance:** Required for regulations like GDPR, HIPAA
4. **Recovery:** Understand what happened before a problem

```sql
-- All important actions are logged
INSERT INTO AuditLogs (user_id, action_type, description)
VALUES (@admin_id, 'USER_DELETED', 'Deleted user: john_doe');
```

### Row-Level Security (RLS)

Advanced feature to control which rows users can see:

```sql
-- Managers can only see users in their department
CREATE SECURITY POLICY DepartmentPolicy
    ADD FILTER PREDICATE dbo.fn_CheckDepartment(department_id) 
    ON dbo.Users;
```

## Table Schema

### Users
| Column | Type | Description |
|--------|------|-------------|
| user_id | INT | Primary key (auto-increment) |
| username | NVARCHAR(50) | Unique login name |
| email | NVARCHAR(100) | Unique email address |
| password_hash | NVARCHAR(255) | bcrypt hashed password |
| first_name | NVARCHAR(50) | User's first name |
| last_name | NVARCHAR(50) | User's last name |
| is_active | BIT | Active status (1=active, 0=inactive) |
| created_at | DATETIME2 | Record creation timestamp |
| updated_at | DATETIME2 | Last update timestamp |

### Roles
| Column | Type | Description |
|--------|------|-------------|
| role_id | INT | Primary key |
| role_name | NVARCHAR(50) | Unique role identifier |
| description | NVARCHAR(255) | Role description |

### Permissions
| Column | Type | Description |
|--------|------|-------------|
| permission_id | INT | Primary key |
| permission_name | NVARCHAR(50) | Unique permission code |
| description | NVARCHAR(255) | What the permission allows |

### AuditLogs
| Column | Type | Description |
|--------|------|-------------|
| log_id | INT | Primary key |
| user_id | INT | Who performed the action |
| action_type | NVARCHAR(50) | Action code (USER_CREATED, etc.) |
| table_affected | NVARCHAR(50) | Which table was modified |
| record_id | INT | ID of affected record |
| old_values | NVARCHAR(MAX) | JSON of values before change |
| new_values | NVARCHAR(MAX) | JSON of values after change |
| description | NVARCHAR(500) | Human-readable description |
| ip_address | NVARCHAR(45) | Client IP address |
| timestamp | DATETIME2 | When it happened |

## Useful Queries

### Check User Permissions
```sql
-- Get all permissions for a specific user
EXEC sp_GetUserPermissions @user_id = 1;

-- Or use the view
SELECT * FROM vw_UserFullPermissions WHERE user_id = 1;
```

### View Audit Trail
```sql
-- Recent activity
SELECT * FROM vw_RecentActivity;

-- All actions by a specific user
SELECT * FROM vw_AuditLogsSummary WHERE user_id = 1;

-- All actions on a specific date
SELECT * FROM vw_AuditLogsSummary 
WHERE CAST(timestamp AS DATE) = '2024-01-15';
```

### Permission Matrix
```sql
-- See which roles have which permissions
SELECT * FROM vw_PermissionMatrix;
```

## Connection String

For Node.js with mssql package:

```javascript
const config = {
    user: 'HRAppUser',
    password: 'YourStrongPassword123!',
    server: 'localhost',
    database: 'HRManagement',
    options: {
        encrypt: true,
        trustServerCertificate: true // For local development only
    }
};
```

## Troubleshooting

### "Login failed" Error
- Verify SQL Server is configured for SQL Server Authentication (not just Windows)
- Check the login exists: `SELECT * FROM sys.server_principals WHERE name = 'HRAppLogin'`

### "Permission denied" Error
- Check user is in correct database role: `SELECT IS_MEMBER('db_hr_admin')`
- Verify GRANT was executed for the required permission

### Stored Procedure Errors
- Check input parameters match expected types
- Look for validation errors in the procedure (RAISERROR messages)
