/*
================================================================================
HR MANAGEMENT SYSTEM - DATABASE VIEWS
================================================================================
File: 05-views.sql
Purpose: Create useful views for reporting and data access
Run Order: 5 (Execute after 04-security.sql)

WHY USE VIEWS?
--------------
1. SIMPLIFY QUERIES: Complex joins become simple SELECT * FROM view_name
2. SECURITY: Expose only the columns/rows users need to see
3. ABSTRACTION: Change underlying tables without breaking application code
4. PERFORMANCE: Can be indexed (materialized views) for faster queries
================================================================================
*/

/*
--------------------------------------------------------------------------------
VIEW: vw_UsersWithRoles
--------------------------------------------------------------------------------
Purpose: Show users with their assigned roles (commonly needed join)
*/
CREATE OR ALTER VIEW vw_UsersWithRoles AS
SELECT 
    u.user_id,
    u.username,
    u.email,
    u.first_name,
    u.last_name,
    u.is_active,
    u.created_at,
    u.updated_at,
    STRING_AGG(r.role_name, ', ') WITHIN GROUP (ORDER BY r.role_name) AS roles,
    COUNT(DISTINCT ur.role_id) AS role_count
FROM Users u
LEFT JOIN UserRoles ur ON u.user_id = ur.user_id
LEFT JOIN Roles r ON ur.role_id = r.role_id
GROUP BY 
    u.user_id, u.username, u.email, u.first_name, 
    u.last_name, u.is_active, u.created_at, u.updated_at;
GO

/*
--------------------------------------------------------------------------------
VIEW: vw_RolesWithPermissions
--------------------------------------------------------------------------------
Purpose: Show roles with their assigned permissions
*/
CREATE OR ALTER VIEW vw_RolesWithPermissions AS
SELECT 
    r.role_id,
    r.role_name,
    r.description AS role_description,
    r.created_at,
    STRING_AGG(p.permission_name, ', ') WITHIN GROUP (ORDER BY p.permission_name) AS permissions,
    COUNT(DISTINCT rp.permission_id) AS permission_count
FROM Roles r
LEFT JOIN RolePermissions rp ON r.role_id = rp.role_id
LEFT JOIN Permissions p ON rp.permission_id = p.permission_id
GROUP BY r.role_id, r.role_name, r.description, r.created_at;
GO

/*
--------------------------------------------------------------------------------
VIEW: vw_UserFullPermissions
--------------------------------------------------------------------------------
Purpose: Show ALL permissions a user has (from roles + direct permissions)
This is the view used to check RBAC permissions
*/
CREATE OR ALTER VIEW vw_UserFullPermissions AS
-- Permissions from roles
SELECT DISTINCT
    u.user_id,
    u.username,
    p.permission_id,
    p.permission_name,
    'Role: ' + r.role_name AS source
FROM Users u
JOIN UserRoles ur ON u.user_id = ur.user_id
JOIN Roles r ON ur.role_id = r.role_id
JOIN RolePermissions rp ON r.role_id = rp.role_id
JOIN Permissions p ON rp.permission_id = p.permission_id

UNION

-- Direct permissions
SELECT DISTINCT
    u.user_id,
    u.username,
    p.permission_id,
    p.permission_name,
    'Direct' AS source
FROM Users u
JOIN UserPermissions up ON u.user_id = up.user_id
JOIN Permissions p ON up.permission_id = p.permission_id;
GO

/*
--------------------------------------------------------------------------------
VIEW: vw_AuditLogsSummary
--------------------------------------------------------------------------------
Purpose: Audit logs with user names for easier reading
*/
CREATE OR ALTER VIEW vw_AuditLogsSummary AS
SELECT 
    al.log_id,
    al.timestamp,
    al.user_id,
    COALESCE(u.username, 'System') AS performed_by,
    al.action_type,
    al.table_affected,
    al.record_id,
    al.description,
    al.ip_address,
    al.old_values,
    al.new_values
FROM AuditLogs al
LEFT JOIN Users u ON al.user_id = u.user_id;
GO

/*
--------------------------------------------------------------------------------
VIEW: vw_RecentActivity
--------------------------------------------------------------------------------
Purpose: Last 100 audit log entries for dashboard display
*/
CREATE OR ALTER VIEW vw_RecentActivity AS
SELECT TOP 100
    al.log_id,
    al.timestamp,
    COALESCE(u.username, 'System') AS performed_by,
    COALESCE(u.first_name + ' ' + u.last_name, 'System') AS performed_by_name,
    al.action_type,
    al.description,
    al.ip_address
FROM AuditLogs al
LEFT JOIN Users u ON al.user_id = u.user_id
ORDER BY al.timestamp DESC;
GO

/*
--------------------------------------------------------------------------------
VIEW: vw_ActiveUsers
--------------------------------------------------------------------------------
Purpose: Only active users (commonly filtered)
*/
CREATE OR ALTER VIEW vw_ActiveUsers AS
SELECT 
    u.user_id,
    u.username,
    u.email,
    u.first_name,
    u.last_name,
    u.created_at,
    STRING_AGG(r.role_name, ', ') WITHIN GROUP (ORDER BY r.role_name) AS roles
FROM Users u
LEFT JOIN UserRoles ur ON u.user_id = ur.user_id
LEFT JOIN Roles r ON ur.role_id = r.role_id
WHERE u.is_active = 1
GROUP BY u.user_id, u.username, u.email, u.first_name, u.last_name, u.created_at;
GO

/*
--------------------------------------------------------------------------------
VIEW: vw_UserStatistics
--------------------------------------------------------------------------------
Purpose: Dashboard statistics about users
*/
CREATE OR ALTER VIEW vw_UserStatistics AS
SELECT 
    (SELECT COUNT(*) FROM Users) AS total_users,
    (SELECT COUNT(*) FROM Users WHERE is_active = 1) AS active_users,
    (SELECT COUNT(*) FROM Users WHERE is_active = 0) AS inactive_users,
    (SELECT COUNT(*) FROM Roles) AS total_roles,
    (SELECT COUNT(*) FROM Permissions) AS total_permissions,
    (SELECT COUNT(*) FROM UserRoles) AS total_role_assignments,
    (SELECT COUNT(*) FROM AuditLogs WHERE timestamp >= DATEADD(DAY, -7, GETDATE())) AS logs_last_7_days;
GO

/*
--------------------------------------------------------------------------------
VIEW: vw_PermissionMatrix
--------------------------------------------------------------------------------
Purpose: Show which roles have which permissions (matrix view)
*/
CREATE OR ALTER VIEW vw_PermissionMatrix AS
SELECT 
    p.permission_name,
    p.description AS permission_description,
    MAX(CASE WHEN r.role_name = 'Admin' THEN 'Yes' ELSE 'No' END) AS Admin,
    MAX(CASE WHEN r.role_name = 'HR' THEN 'Yes' ELSE 'No' END) AS HR,
    MAX(CASE WHEN r.role_name = 'Manager' THEN 'Yes' ELSE 'No' END) AS Manager,
    MAX(CASE WHEN r.role_name = 'Employee' THEN 'Yes' ELSE 'No' END) AS Employee
FROM Permissions p
LEFT JOIN RolePermissions rp ON p.permission_id = rp.permission_id
LEFT JOIN Roles r ON rp.role_id = r.role_id
GROUP BY p.permission_name, p.description
ORDER BY p.permission_name;
GO

PRINT 'Views created successfully!';
PRINT '';
PRINT 'Available Views:';
PRINT '- vw_UsersWithRoles: Users with their role names';
PRINT '- vw_RolesWithPermissions: Roles with permission lists';
PRINT '- vw_UserFullPermissions: All user permissions (RBAC check)';
PRINT '- vw_AuditLogsSummary: Audit logs with usernames';
PRINT '- vw_RecentActivity: Last 100 activities for dashboard';
PRINT '- vw_ActiveUsers: Only active users';
PRINT '- vw_UserStatistics: Dashboard statistics';
PRINT '- vw_PermissionMatrix: Role-permission matrix';
