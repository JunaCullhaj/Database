/*
-- Create the database 
-- CREATE DATABASE HRManagement;
-- GO
-- USE HRManagement;
-- GO

/*
TABLE: Users
*/
CREATE TABLE Users (
    user_id INT IDENTITY(1,1) PRIMARY KEY,     -- Auto-incrementing primary key
    username NVARCHAR(50) NOT NULL,             -- Login username
    email NVARCHAR(100) NOT NULL,               -- User's email address
    password_hash NVARCHAR(255) NOT NULL,       -- bcrypt hashed password (60 chars typically)
    first_name NVARCHAR(50),                    -- User's first name
    last_name NVARCHAR(50),                     -- User's last name
    is_active BIT DEFAULT 1,                    -- 1 = active, 0 = deactivated
    created_at DATETIME2 DEFAULT GETDATE(),    -- Record creation timestamp
    updated_at DATETIME2 DEFAULT GETDATE(),    -- Last update timestamp
    
    -- Constraints ensure data integrity
    CONSTRAINT UQ_Users_Username UNIQUE (username),
    CONSTRAINT UQ_Users_Email UNIQUE (email),
    CONSTRAINT CK_Users_Username_Length CHECK (LEN(username) >= 3),
    CONSTRAINT CK_Users_Email_Format CHECK (email LIKE '%_@__%.__%')
);
GO

/*
TABLE: Roles
*/
CREATE TABLE Roles (
    role_id INT IDENTITY(1,1) PRIMARY KEY,
    role_name NVARCHAR(50) NOT NULL,           -- Role identifier (e.g., 'Admin')
    description NVARCHAR(255),                  -- Human-readable description
    created_at DATETIME2 DEFAULT GETDATE(),
    
    CONSTRAINT UQ_Roles_RoleName UNIQUE (role_name)
);
GO

/*
TABLE: Permissions
*/
CREATE TABLE Permissions (
    permission_id INT IDENTITY(1,1) PRIMARY KEY,
    permission_name NVARCHAR(50) NOT NULL,     -- Permission code (e.g., 'create_user')
    description NVARCHAR(255),                  -- What this permission allows
    
    CONSTRAINT UQ_Permissions_PermissionName UNIQUE (permission_name)
);
GO

/*
TABLE: RolePermissions (Junction Table)
*/
CREATE TABLE RolePermissions (
    role_permission_id INT IDENTITY(1,1) PRIMARY KEY,
    role_id INT NOT NULL,
    permission_id INT NOT NULL,
    
    -- Foreign keys create the relationship
    CONSTRAINT FK_RolePermissions_Role FOREIGN KEY (role_id) 
        REFERENCES Roles(role_id) ON DELETE CASCADE,
    CONSTRAINT FK_RolePermissions_Permission FOREIGN KEY (permission_id) 
        REFERENCES Permissions(permission_id) ON DELETE CASCADE,
    
    -- Prevent duplicate role-permission assignments
    CONSTRAINT UQ_RolePermission UNIQUE (role_id, permission_id)
);
GO

/*
TABLE: UserRoles (Junction Table)
*/
CREATE TABLE UserRoles (
    user_role_id INT IDENTITY(1,1) PRIMARY KEY,
    user_id INT NOT NULL,
    role_id INT NOT NULL,
    assigned_at DATETIME2 DEFAULT GETDATE(),   -- When the role was assigned
    assigned_by INT,                            -- Who assigned the role
    
    CONSTRAINT FK_UserRoles_User FOREIGN KEY (user_id) 
        REFERENCES Users(user_id) ON DELETE CASCADE,
    CONSTRAINT FK_UserRoles_Role FOREIGN KEY (role_id) 
        REFERENCES Roles(role_id) ON DELETE CASCADE,
    CONSTRAINT FK_UserRoles_AssignedBy FOREIGN KEY (assigned_by) 
        REFERENCES Users(user_id),
    
    -- Each user can only have each role once
    CONSTRAINT UQ_UserRole UNIQUE (user_id, role_id)
);
GO

/*
TABLE: UserPermissions (Junction Table)
*/
CREATE TABLE UserPermissions (
    user_permission_id INT IDENTITY(1,1) PRIMARY KEY,
    user_id INT NOT NULL,
    permission_id INT NOT NULL,
    granted_at DATETIME2 DEFAULT GETDATE(),
    granted_by INT,
    
    CONSTRAINT FK_UserPermissions_User FOREIGN KEY (user_id) 
        REFERENCES Users(user_id) ON DELETE CASCADE,
    CONSTRAINT FK_UserPermissions_Permission FOREIGN KEY (permission_id) 
        REFERENCES Permissions(permission_id) ON DELETE CASCADE,
    CONSTRAINT FK_UserPermissions_GrantedBy FOREIGN KEY (granted_by) 
        REFERENCES Users(user_id),
    
    CONSTRAINT UQ_UserPermission UNIQUE (user_id, permission_id)
);
GO

/*
TABLE: AuditLogs
*/
CREATE TABLE AuditLogs (
    log_id INT IDENTITY(1,1) PRIMARY KEY,
    user_id INT,                               -- Who performed the action (NULL = system)
    action_type NVARCHAR(50) NOT NULL,         -- Action code (e.g., 'USER_CREATED')
    table_affected NVARCHAR(50),               -- Which table was modified
    record_id INT,                             -- ID of the affected record
    old_values NVARCHAR(MAX),                  -- JSON of values before change
    new_values NVARCHAR(MAX),                  -- JSON of values after change
    description NVARCHAR(500),                 -- Human-readable description
    ip_address NVARCHAR(45),                   -- IPv4 or IPv6 address
    user_agent NVARCHAR(255),                  -- Browser/client info
    timestamp DATETIME2 DEFAULT GETDATE(),
    
    CONSTRAINT FK_AuditLogs_User FOREIGN KEY (user_id) 
        REFERENCES Users(user_id) ON DELETE SET NULL -- Keep logs even if user deleted
);
GO

/*
INDEXES
*/

-- User lookups are very frequent (login, profile, etc.)
CREATE INDEX IX_Users_Email ON Users(email);
CREATE INDEX IX_Users_Username ON Users(username);
CREATE INDEX IX_Users_IsActive ON Users(is_active);

-- Audit log queries often filter by user, date, and action type
CREATE INDEX IX_AuditLogs_UserId ON AuditLogs(user_id);
CREATE INDEX IX_AuditLogs_Timestamp ON AuditLogs(timestamp DESC);
CREATE INDEX IX_AuditLogs_ActionType ON AuditLogs(action_type);
CREATE INDEX IX_AuditLogs_TableAffected ON AuditLogs(table_affected);

-- Role and permission lookups
CREATE INDEX IX_UserRoles_UserId ON UserRoles(user_id);
CREATE INDEX IX_UserRoles_RoleId ON UserRoles(role_id);
CREATE INDEX IX_UserPermissions_UserId ON UserPermissions(user_id);
CREATE INDEX IX_RolePermissions_RoleId ON RolePermissions(role_id);

GO

/*
TRIGGERS
*/

-- Automatically update 'updated_at' when Users table is modified
CREATE TRIGGER TR_Users_UpdateTimestamp
ON Users
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE Users 
    SET updated_at = GETDATE()
    WHERE user_id IN (SELECT user_id FROM inserted);
END;
GO

PRINT 'Schema created successfully!';
PRINT 'Next: Run 02-seed-data.sql to insert default data';
