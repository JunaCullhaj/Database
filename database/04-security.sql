/*
================================================================================
HR MANAGEMENT SYSTEM - DATABASE SECURITY
================================================================================
File: 04-security.sql
Purpose: Implement database-level security using GRANT/REVOKE and RLS
Run Order: 4 (Execute after 03-stored-procedures.sql)

SECURITY CONCEPTS EXPLAINED:
----------------------------
1. PRINCIPLE OF LEAST PRIVILEGE
   - Users/applications should only have permissions they absolutely need
   - If they don't need DELETE, don't grant it

2. DATABASE ROLES
   - Group permissions into roles (similar to application roles but at DB level)
   - Makes permission management easier and more consistent

3. GRANT/REVOKE
   - GRANT: Give a permission to a user/role
   - REVOKE: Remove a permission from a user/role
   - DENY: Explicitly block a permission (overrides GRANT)

4. ROW-LEVEL SECURITY (RLS)
   - Control which rows a user can see/modify based on their identity
   - Example: Managers can only see employees in their department

================================================================================
*/

/*
--------------------------------------------------------------------------------
SECTION 1: DATABASE ROLES
--------------------------------------------------------------------------------
Create database roles that mirror application access levels
These are SQL Server database roles, separate from application roles
*/

-- Drop existing roles if they exist (for re-running script)
IF EXISTS (SELECT 1 FROM sys.database_principals WHERE name = 'db_hr_admin')
    DROP ROLE db_hr_admin;
IF EXISTS (SELECT 1 FROM sys.database_principals WHERE name = 'db_hr_standard')
    DROP ROLE db_hr_standard;
IF EXISTS (SELECT 1 FROM sys.database_principals WHERE name = 'db_hr_readonly')
    DROP ROLE db_hr_readonly;
GO

-- Create database roles
CREATE ROLE db_hr_admin;       -- Full access to HR data
CREATE ROLE db_hr_standard;    -- Standard operations (no deletes)
CREATE ROLE db_hr_readonly;    -- Read-only access
GO

PRINT 'Database roles created';

/*
--------------------------------------------------------------------------------
SECTION 2: TABLE PERMISSIONS (GRANT/REVOKE)
--------------------------------------------------------------------------------
Assign table-level permissions to database roles
*/

-- ========== db_hr_admin: Full Access ==========
-- Admin can do everything except delete audit logs
GRANT SELECT, INSERT, UPDATE, DELETE ON Users TO db_hr_admin;
GRANT SELECT, INSERT, UPDATE, DELETE ON Roles TO db_hr_admin;
GRANT SELECT, INSERT, UPDATE, DELETE ON Permissions TO db_hr_admin;
GRANT SELECT, INSERT, UPDATE, DELETE ON RolePermissions TO db_hr_admin;
GRANT SELECT, INSERT, UPDATE, DELETE ON UserRoles TO db_hr_admin;
GRANT SELECT, INSERT, UPDATE, DELETE ON UserPermissions TO db_hr_admin;

-- Admin can READ and INSERT audit logs, but NEVER delete them
GRANT SELECT, INSERT ON AuditLogs TO db_hr_admin;
-- Explicitly deny delete on audit logs (security requirement)
DENY DELETE ON AuditLogs TO db_hr_admin;

PRINT 'db_hr_admin permissions granted';

-- ========== db_hr_standard: Standard Operations ==========
-- Can read and modify users, but cannot delete
GRANT SELECT, INSERT, UPDATE ON Users TO db_hr_standard;
GRANT SELECT ON Roles TO db_hr_standard;
GRANT SELECT ON Permissions TO db_hr_standard;
GRANT SELECT ON RolePermissions TO db_hr_standard;
GRANT SELECT, INSERT ON UserRoles TO db_hr_standard;
GRANT SELECT, INSERT ON UserPermissions TO db_hr_standard;
GRANT SELECT, INSERT ON AuditLogs TO db_hr_standard;

-- Standard users cannot delete users (soft delete only via stored procedure)
DENY DELETE ON Users TO db_hr_standard;
DENY DELETE ON UserRoles TO db_hr_standard;
DENY DELETE ON UserPermissions TO db_hr_standard;

PRINT 'db_hr_standard permissions granted';

-- ========== db_hr_readonly: Read Only ==========
-- Can only view data, cannot modify anything
GRANT SELECT ON Users TO db_hr_readonly;
GRANT SELECT ON Roles TO db_hr_readonly;
GRANT SELECT ON Permissions TO db_hr_readonly;
GRANT SELECT ON RolePermissions TO db_hr_readonly;
GRANT SELECT ON UserRoles TO db_hr_readonly;
GRANT SELECT ON UserPermissions TO db_hr_readonly;
GRANT SELECT ON AuditLogs TO db_hr_readonly;

PRINT 'db_hr_readonly permissions granted';

/*
--------------------------------------------------------------------------------
SECTION 3: STORED PROCEDURE PERMISSIONS
--------------------------------------------------------------------------------
Control who can execute which procedures
*/

-- Admin can execute all procedures
GRANT EXECUTE ON sp_CreateUser TO db_hr_admin;
GRANT EXECUTE ON sp_UpdateUser TO db_hr_admin;
GRANT EXECUTE ON sp_DeleteUser TO db_hr_admin;
GRANT EXECUTE ON sp_AssignRoleToUser TO db_hr_admin;
GRANT EXECUTE ON sp_RevokeRoleFromUser TO db_hr_admin;
GRANT EXECUTE ON sp_AssignPermissionToUser TO db_hr_admin;
GRANT EXECUTE ON sp_RevokePermissionFromUser TO db_hr_admin;
GRANT EXECUTE ON sp_GetUserPermissions TO db_hr_admin;
GRANT EXECUTE ON sp_AuthenticateUser TO db_hr_admin;
GRANT EXECUTE ON sp_LogAction TO db_hr_admin;
GRANT EXECUTE ON sp_CreateRole TO db_hr_admin;

-- Standard users can execute most procedures except delete
GRANT EXECUTE ON sp_CreateUser TO db_hr_standard;
GRANT EXECUTE ON sp_UpdateUser TO db_hr_standard;
GRANT EXECUTE ON sp_AssignRoleToUser TO db_hr_standard;
GRANT EXECUTE ON sp_GetUserPermissions TO db_hr_standard;
GRANT EXECUTE ON sp_AuthenticateUser TO db_hr_standard;
GRANT EXECUTE ON sp_LogAction TO db_hr_standard;

-- Deny delete procedure to standard users
DENY EXECUTE ON sp_DeleteUser TO db_hr_standard;

-- Readonly users can only authenticate and view permissions
GRANT EXECUTE ON sp_GetUserPermissions TO db_hr_readonly;
GRANT EXECUTE ON sp_AuthenticateUser TO db_hr_readonly;

PRINT 'Stored procedure permissions granted';

/*
--------------------------------------------------------------------------------
SECTION 4: COLUMN-LEVEL SECURITY
--------------------------------------------------------------------------------
Restrict access to sensitive columns (like password_hash)
*/

-- Deny direct access to password_hash for readonly role
DENY SELECT ON Users(password_hash) TO db_hr_readonly;

-- Standard users can see password_hash (needed for auth via stored proc)
-- But in practice, authentication should go through sp_AuthenticateUser

PRINT 'Column-level security applied';

/*
--------------------------------------------------------------------------------
SECTION 5: VIEW FOR RESTRICTED DATA ACCESS
--------------------------------------------------------------------------------
Views can provide filtered access to data
*/

-- View that excludes sensitive data (safe for reporting)
CREATE OR ALTER VIEW vw_UsersPublic AS
SELECT 
    user_id,
    username,
    email,
    first_name,
    last_name,
    is_active,
    created_at
    -- password_hash is NOT included
FROM Users;
GO

-- Grant readonly users access to the view instead of the table
GRANT SELECT ON vw_UsersPublic TO db_hr_readonly;

-- View for user permissions summary
CREATE OR ALTER VIEW vw_UserPermissionsSummary AS
SELECT 
    u.user_id,
    u.username,
    u.email,
    r.role_name,
    STRING_AGG(p.permission_name, ', ') AS permissions
FROM Users u
LEFT JOIN UserRoles ur ON u.user_id = ur.user_id
LEFT JOIN Roles r ON ur.role_id = r.role_id
LEFT JOIN RolePermissions rp ON r.role_id = rp.role_id
LEFT JOIN Permissions p ON rp.permission_id = p.permission_id
GROUP BY u.user_id, u.username, u.email, r.role_name;
GO

GRANT SELECT ON vw_UserPermissionsSummary TO db_hr_readonly;
GRANT SELECT ON vw_UserPermissionsSummary TO db_hr_standard;
GRANT SELECT ON vw_UserPermissionsSummary TO db_hr_admin;

PRINT 'Security views created';

/*
--------------------------------------------------------------------------------
SECTION 6: ROW-LEVEL SECURITY (RLS) - ADVANCED FEATURE
--------------------------------------------------------------------------------
RLS allows you to control which rows a user can access based on their identity
This is useful for multi-tenant apps or hierarchical data access

NOTE: This is an OPTIONAL advanced feature. The code below demonstrates
how it could be implemented for a scenario where managers can only see
users they manage.

UNCOMMENT THE SECTION BELOW TO ENABLE RLS
*/

/*
-- Example: Row-Level Security for department-based access

-- Add department_id to Users table (if implementing department-based RLS)
-- ALTER TABLE Users ADD department_id INT NULL;

-- Create a security predicate function
CREATE OR ALTER FUNCTION security.fn_UserAccessPredicate(@user_id INT)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN (
    SELECT 1 AS access_granted
    WHERE 
        -- Admins can see all users
        IS_MEMBER('db_hr_admin') = 1
        -- Or the user is viewing their own record
        OR @user_id = CAST(SESSION_CONTEXT(N'current_user_id') AS INT)
        -- Or the user is a manager in the same department (requires department_id)
        -- OR EXISTS (
        --     SELECT 1 FROM dbo.Users u1
        --     JOIN dbo.Users u2 ON u1.department_id = u2.department_id
        --     WHERE u1.user_id = @user_id 
        --     AND u2.user_id = CAST(SESSION_CONTEXT(N'current_user_id') AS INT)
        --     AND u2.is_manager = 1
        -- )
);
GO

-- Apply the security policy to the Users table
CREATE SECURITY POLICY UserAccessPolicy
    ADD FILTER PREDICATE security.fn_UserAccessPredicate(user_id) ON dbo.Users,
    ADD BLOCK PREDICATE security.fn_UserAccessPredicate(user_id) ON dbo.Users
WITH (STATE = ON);

-- To use RLS, set the session context when connecting:
-- EXEC sp_set_session_context @key = N'current_user_id', @value = 123;
*/

PRINT '';
PRINT '================================================================================';
PRINT 'DATABASE SECURITY CONFIGURATION COMPLETE';
PRINT '================================================================================';
PRINT '';
PRINT 'Summary of Database Roles:';
PRINT '- db_hr_admin: Full access (except deleting audit logs)';
PRINT '- db_hr_standard: Create/update users, no deletes';
PRINT '- db_hr_readonly: View-only access to non-sensitive data';
PRINT '';
PRINT 'Security Features Implemented:';
PRINT '1. Table-level GRANT/REVOKE permissions';
PRINT '2. Stored procedure execution permissions';
PRINT '3. Column-level security (password_hash restricted)';
PRINT '4. Security views for filtered data access';
PRINT '5. Row-Level Security (RLS) template (commented out)';
PRINT '';
PRINT 'IMPORTANT: Create database users and add them to appropriate roles:';
PRINT '  CREATE USER [AppServiceAccount] FROM LOGIN [AppLogin];';
PRINT '  ALTER ROLE db_hr_admin ADD MEMBER [AppServiceAccount];';
PRINT '';
