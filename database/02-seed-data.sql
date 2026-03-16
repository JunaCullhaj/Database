/*
================================================================================
HR MANAGEMENT SYSTEM - SEED DATA
================================================================================
File: 02-seed-data.sql
Purpose: Insert default roles, permissions, and admin user
Run Order: 2 (Execute after 01-schema.sql)

IMPORTANT: 
- The admin password below is pre-hashed using bcrypt (12 rounds)
- Default password is: Admin@123 (CHANGE THIS IN PRODUCTION!)
- Generate new hashes using Node.js: bcrypt.hashSync('YourPassword', 12)
================================================================================
*/

/*
--------------------------------------------------------------------------------
INSERT: Default Permissions
--------------------------------------------------------------------------------
These are the granular actions users can perform in the system
*/
INSERT INTO Permissions (permission_name, description) VALUES
-- User Management
('create_user', 'Create new user accounts'),
('view_users', 'View user list and details'),
('edit_user', 'Edit existing user information'),
('delete_user', 'Delete/deactivate user accounts'),

-- Role Management
('create_role', 'Create new roles'),
('view_roles', 'View role list and details'),
('edit_role', 'Edit existing roles'),
('delete_role', 'Delete roles'),
('manage_roles', 'Assign and revoke user roles'),

-- Permission Management
('view_permissions', 'View available permissions'),
('manage_permissions', 'Assign and revoke user permissions'),

-- Audit Logs
('view_logs', 'View audit log history'),
('export_logs', 'Export audit logs to file'),

-- System Administration
('system_settings', 'Access system configuration'),
('manage_security', 'Manage security settings');
GO

/*
--------------------------------------------------------------------------------
INSERT: Default Roles
--------------------------------------------------------------------------------
Standard organizational roles with clear separation of duties
*/
INSERT INTO Roles (role_name, description) VALUES
('Admin', 'Full system access - can manage all users, roles, and settings'),
('HR', 'Human Resources - can manage users and view reports'),
('Manager', 'Department Manager - can view team members and logs'),
('Employee', 'Standard employee - basic self-service access');
GO

/*
--------------------------------------------------------------------------------
INSERT: Role-Permission Mappings
--------------------------------------------------------------------------------
This defines what each role can do
*/

-- Admin gets ALL permissions
INSERT INTO RolePermissions (role_id, permission_id)
SELECT 
    (SELECT role_id FROM Roles WHERE role_name = 'Admin'),
    permission_id
FROM Permissions;
GO

-- HR Role: User management + viewing
INSERT INTO RolePermissions (role_id, permission_id)
SELECT 
    (SELECT role_id FROM Roles WHERE role_name = 'HR'),
    permission_id
FROM Permissions 
WHERE permission_name IN (
    'create_user', 'view_users', 'edit_user', 'delete_user',
    'view_roles', 'manage_roles',
    'view_permissions', 
    'view_logs'
);
GO

-- Manager Role: Viewing only
INSERT INTO RolePermissions (role_id, permission_id)
SELECT 
    (SELECT role_id FROM Roles WHERE role_name = 'Manager'),
    permission_id
FROM Permissions 
WHERE permission_name IN (
    'view_users',
    'view_roles',
    'view_logs'
);
GO

-- Employee Role: Minimal access (view only)
INSERT INTO RolePermissions (role_id, permission_id)
SELECT 
    (SELECT role_id FROM Roles WHERE role_name = 'Employee'),
    permission_id
FROM Permissions 
WHERE permission_name IN (
    'view_users'  -- Can only view basic user directory
);
GO

/*
--------------------------------------------------------------------------------
INSERT: Default Admin User
--------------------------------------------------------------------------------
SECURITY NOTE:
- Password 'Admin@123' is hashed with bcrypt (12 rounds)
- The hash below was generated using: bcrypt.hashSync('Admin@123', 12)
- ALWAYS change this password after first login in production!
*/
INSERT INTO Users (username, email, password_hash, first_name, last_name, is_active)
VALUES (
    'admin',
    'admin@company.com',
    -- bcrypt hash of 'Admin@123' (12 rounds)
    '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/X4.G8HkdqOy7qE3Uy',
    'System',
    'Administrator',
    1
);
GO

-- Assign Admin role to the admin user
INSERT INTO UserRoles (user_id, role_id, assigned_by)
VALUES (
    (SELECT user_id FROM Users WHERE username = 'admin'),
    (SELECT role_id FROM Roles WHERE role_name = 'Admin'),
    NULL  -- Self-assigned (system created)
);
GO

/*
--------------------------------------------------------------------------------
INSERT: Sample Users for Testing (Optional - Comment out in production)
--------------------------------------------------------------------------------
*/
-- HR Manager
INSERT INTO Users (username, email, password_hash, first_name, last_name)
VALUES ('hr_manager', 'hr@company.com', 
    '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/X4.G8HkdqOy7qE3Uy', 
    'Sarah', 'Johnson');

INSERT INTO UserRoles (user_id, role_id)
VALUES (
    (SELECT user_id FROM Users WHERE username = 'hr_manager'),
    (SELECT role_id FROM Roles WHERE role_name = 'HR')
);

-- Department Manager
INSERT INTO Users (username, email, password_hash, first_name, last_name)
VALUES ('dept_manager', 'manager@company.com', 
    '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/X4.G8HkdqOy7qE3Uy', 
    'Michael', 'Chen');

INSERT INTO UserRoles (user_id, role_id)
VALUES (
    (SELECT user_id FROM Users WHERE username = 'dept_manager'),
    (SELECT role_id FROM Roles WHERE role_name = 'Manager')
);

-- Regular Employee
INSERT INTO Users (username, email, password_hash, first_name, last_name)
VALUES ('john_doe', 'john.doe@company.com', 
    '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/X4.G8HkdqOy7qE3Uy', 
    'John', 'Doe');

INSERT INTO UserRoles (user_id, role_id)
VALUES (
    (SELECT user_id FROM Users WHERE username = 'john_doe'),
    (SELECT role_id FROM Roles WHERE role_name = 'Employee')
);
GO

/*
--------------------------------------------------------------------------------
INSERT: Initial Audit Log Entry
--------------------------------------------------------------------------------
*/
INSERT INTO AuditLogs (user_id, action_type, table_affected, description)
VALUES (
    (SELECT user_id FROM Users WHERE username = 'admin'),
    'SYSTEM_INIT',
    'System',
    'HR Management System initialized with default data'
);
GO

/*
--------------------------------------------------------------------------------
VERIFICATION QUERIES
--------------------------------------------------------------------------------
Run these to verify the seed data was inserted correctly
*/
PRINT '=== Verification Results ===';
PRINT '';

SELECT 'Permissions Count: ' + CAST(COUNT(*) AS NVARCHAR) FROM Permissions;
SELECT 'Roles Count: ' + CAST(COUNT(*) AS NVARCHAR) FROM Roles;
SELECT 'Users Count: ' + CAST(COUNT(*) AS NVARCHAR) FROM Users;
SELECT 'Role-Permission Mappings: ' + CAST(COUNT(*) AS NVARCHAR) FROM RolePermissions;
SELECT 'User-Role Assignments: ' + CAST(COUNT(*) AS NVARCHAR) FROM UserRoles;

-- Show role-permission summary
PRINT '';
PRINT '=== Role Permissions Summary ===';
SELECT 
    r.role_name,
    COUNT(rp.permission_id) AS permission_count
FROM Roles r
LEFT JOIN RolePermissions rp ON r.role_id = rp.role_id
GROUP BY r.role_name
ORDER BY permission_count DESC;

PRINT '';
PRINT 'Seed data inserted successfully!';
PRINT 'Default admin credentials: admin / Admin@123';
PRINT 'IMPORTANT: Change the admin password after first login!';
PRINT '';
PRINT 'Next: Run 03-stored-procedures.sql';
