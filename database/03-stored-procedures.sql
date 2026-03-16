/*
================================================================================
HR MANAGEMENT SYSTEM - STORED PROCEDURES
================================================================================
File: 03-stored-procedures.sql
Purpose: Secure database operations with input validation and audit logging
Run Order: 3 (Execute after 02-seed-data.sql)

WHY USE STORED PROCEDURES?
--------------------------
1. SQL INJECTION PREVENTION: Parameters are type-checked and never concatenated
2. CENTRALIZED LOGIC: Business rules in one place, not scattered in app code
3. PERFORMANCE: Execution plans are cached and reused
4. SECURITY: Users can be granted EXECUTE permission without direct table access
5. AUDIT TRAIL: All operations can log automatically

================================================================================
*/

/*
--------------------------------------------------------------------------------
PROCEDURE: sp_CreateUser
--------------------------------------------------------------------------------
Purpose: Safely create a new user with validation and audit logging
Security: Uses parameterized inputs, validates data, logs the action
*/
CREATE OR ALTER PROCEDURE sp_CreateUser
    @username NVARCHAR(50),
    @email NVARCHAR(100),
    @password_hash NVARCHAR(255),
    @first_name NVARCHAR(50) = NULL,
    @last_name NVARCHAR(50) = NULL,
    @created_by INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    
    BEGIN TRY
        BEGIN TRANSACTION;
        
        -- ========== INPUT VALIDATION ==========
        -- Validate username length
        IF @username IS NULL OR LEN(TRIM(@username)) < 3
        BEGIN
            RAISERROR('Username must be at least 3 characters', 16, 1);
            RETURN;
        END
        
        -- Validate email format (basic check)
        IF @email IS NULL OR @email NOT LIKE '%_@__%.__%'
        BEGIN
            RAISERROR('Invalid email format', 16, 1);
            RETURN;
        END
        
        -- Validate password hash exists
        IF @password_hash IS NULL OR LEN(@password_hash) < 20
        BEGIN
            RAISERROR('Invalid password hash', 16, 1);
            RETURN;
        END
        
        -- ========== DUPLICATE CHECKS ==========
        IF EXISTS (SELECT 1 FROM Users WHERE username = @username)
        BEGIN
            RAISERROR('Username already exists', 16, 1);
            RETURN;
        END
        
        IF EXISTS (SELECT 1 FROM Users WHERE email = @email)
        BEGIN
            RAISERROR('Email already exists', 16, 1);
            RETURN;
        END
        
        -- ========== INSERT USER ==========
        INSERT INTO Users (username, email, password_hash, first_name, last_name)
        VALUES (
            TRIM(@username), 
            LOWER(TRIM(@email)),  -- Normalize email to lowercase
            @password_hash, 
            TRIM(@first_name), 
            TRIM(@last_name)
        );
        
        DECLARE @new_user_id INT = SCOPE_IDENTITY();
        
        -- ========== AUDIT LOG ==========
        INSERT INTO AuditLogs (user_id, action_type, table_affected, record_id, new_values, description)
        VALUES (
            @created_by,
            'USER_CREATED',
            'Users',
            @new_user_id,
            (SELECT username, email, first_name, last_name FROM Users WHERE user_id = @new_user_id FOR JSON PATH, WITHOUT_ARRAY_WRAPPER),
            'Created new user: ' + @username
        );
        
        COMMIT TRANSACTION;
        
        -- Return the new user's ID
        SELECT @new_user_id AS user_id, 'User created successfully' AS message;
        
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
            
        -- Re-throw the error
        THROW;
    END CATCH
END;
GO

/*
--------------------------------------------------------------------------------
PROCEDURE: sp_UpdateUser
--------------------------------------------------------------------------------
Purpose: Safely update user information with change tracking
*/
CREATE OR ALTER PROCEDURE sp_UpdateUser
    @user_id INT,
    @email NVARCHAR(100) = NULL,
    @first_name NVARCHAR(50) = NULL,
    @last_name NVARCHAR(50) = NULL,
    @is_active BIT = NULL,
    @updated_by INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    
    BEGIN TRY
        BEGIN TRANSACTION;
        
        -- Verify user exists
        IF NOT EXISTS (SELECT 1 FROM Users WHERE user_id = @user_id)
        BEGIN
            RAISERROR('User not found', 16, 1);
            RETURN;
        END
        
        -- Store old values for audit
        DECLARE @old_values NVARCHAR(MAX);
        SELECT @old_values = (
            SELECT email, first_name, last_name, is_active 
            FROM Users WHERE user_id = @user_id 
            FOR JSON PATH, WITHOUT_ARRAY_WRAPPER
        );
        
        -- Check email uniqueness if being changed
        IF @email IS NOT NULL AND EXISTS (
            SELECT 1 FROM Users 
            WHERE email = @email AND user_id != @user_id
        )
        BEGIN
            RAISERROR('Email already in use by another user', 16, 1);
            RETURN;
        END
        
        -- Update only provided fields (NULL = keep current value)
        UPDATE Users SET
            email = COALESCE(LOWER(TRIM(@email)), email),
            first_name = COALESCE(TRIM(@first_name), first_name),
            last_name = COALESCE(TRIM(@last_name), last_name),
            is_active = COALESCE(@is_active, is_active)
            -- updated_at is handled by trigger
        WHERE user_id = @user_id;
        
        -- Store new values for audit
        DECLARE @new_values NVARCHAR(MAX);
        SELECT @new_values = (
            SELECT email, first_name, last_name, is_active 
            FROM Users WHERE user_id = @user_id 
            FOR JSON PATH, WITHOUT_ARRAY_WRAPPER
        );
        
        -- Audit log
        INSERT INTO AuditLogs (user_id, action_type, table_affected, record_id, old_values, new_values, description)
        VALUES (
            @updated_by,
            'USER_UPDATED',
            'Users',
            @user_id,
            @old_values,
            @new_values,
            'Updated user ID: ' + CAST(@user_id AS NVARCHAR)
        );
        
        COMMIT TRANSACTION;
        SELECT @user_id AS user_id, 'User updated successfully' AS message;
        
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

/*
--------------------------------------------------------------------------------
PROCEDURE: sp_DeleteUser (Soft Delete)
--------------------------------------------------------------------------------
Purpose: Deactivate a user rather than permanently deleting
Why Soft Delete? Preserves audit trail and allows recovery
*/
CREATE OR ALTER PROCEDURE sp_DeleteUser
    @user_id INT,
    @deleted_by INT = NULL,
    @hard_delete BIT = 0  -- Set to 1 for permanent deletion
AS
BEGIN
    SET NOCOUNT ON;
    
    BEGIN TRY
        BEGIN TRANSACTION;
        
        -- Verify user exists
        DECLARE @username NVARCHAR(50);
        SELECT @username = username FROM Users WHERE user_id = @user_id;
        
        IF @username IS NULL
        BEGIN
            RAISERROR('User not found', 16, 1);
            RETURN;
        END
        
        -- Prevent self-deletion
        IF @user_id = @deleted_by
        BEGIN
            RAISERROR('Cannot delete your own account', 16, 1);
            RETURN;
        END
        
        IF @hard_delete = 1
        BEGIN
            -- Permanent deletion (use with caution!)
            DELETE FROM Users WHERE user_id = @user_id;
            
            INSERT INTO AuditLogs (user_id, action_type, table_affected, record_id, description)
            VALUES (@deleted_by, 'USER_HARD_DELETED', 'Users', @user_id, 
                'Permanently deleted user: ' + @username);
        END
        ELSE
        BEGIN
            -- Soft delete (recommended)
            UPDATE Users SET is_active = 0 WHERE user_id = @user_id;
            
            INSERT INTO AuditLogs (user_id, action_type, table_affected, record_id, description)
            VALUES (@deleted_by, 'USER_DEACTIVATED', 'Users', @user_id, 
                'Deactivated user: ' + @username);
        END
        
        COMMIT TRANSACTION;
        SELECT @user_id AS user_id, 'User deleted successfully' AS message;
        
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

/*
--------------------------------------------------------------------------------
PROCEDURE: sp_AssignRoleToUser
--------------------------------------------------------------------------------
Purpose: Assign a role to a user
*/
CREATE OR ALTER PROCEDURE sp_AssignRoleToUser
    @user_id INT,
    @role_id INT,
    @assigned_by INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    
    BEGIN TRY
        BEGIN TRANSACTION;
        
        -- Verify user exists
        IF NOT EXISTS (SELECT 1 FROM Users WHERE user_id = @user_id)
        BEGIN
            RAISERROR('User not found', 16, 1);
            RETURN;
        END
        
        -- Verify role exists
        DECLARE @role_name NVARCHAR(50);
        SELECT @role_name = role_name FROM Roles WHERE role_id = @role_id;
        
        IF @role_name IS NULL
        BEGIN
            RAISERROR('Role not found', 16, 1);
            RETURN;
        END
        
        -- Check if already assigned
        IF EXISTS (SELECT 1 FROM UserRoles WHERE user_id = @user_id AND role_id = @role_id)
        BEGIN
            RAISERROR('User already has this role', 16, 1);
            RETURN;
        END
        
        -- Assign the role
        INSERT INTO UserRoles (user_id, role_id, assigned_by)
        VALUES (@user_id, @role_id, @assigned_by);
        
        -- Audit log
        DECLARE @username NVARCHAR(50);
        SELECT @username = username FROM Users WHERE user_id = @user_id;
        
        INSERT INTO AuditLogs (user_id, action_type, table_affected, record_id, description)
        VALUES (@assigned_by, 'ROLE_ASSIGNED', 'UserRoles', @user_id,
            'Assigned role "' + @role_name + '" to user "' + @username + '"');
        
        COMMIT TRANSACTION;
        SELECT 'Role assigned successfully' AS message;
        
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

/*
--------------------------------------------------------------------------------
PROCEDURE: sp_RevokeRoleFromUser
--------------------------------------------------------------------------------
Purpose: Remove a role from a user
*/
CREATE OR ALTER PROCEDURE sp_RevokeRoleFromUser
    @user_id INT,
    @role_id INT,
    @revoked_by INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    
    BEGIN TRY
        BEGIN TRANSACTION;
        
        -- Get details for audit
        DECLARE @username NVARCHAR(50), @role_name NVARCHAR(50);
        SELECT @username = username FROM Users WHERE user_id = @user_id;
        SELECT @role_name = role_name FROM Roles WHERE role_id = @role_id;
        
        -- Remove the role
        DELETE FROM UserRoles WHERE user_id = @user_id AND role_id = @role_id;
        
        IF @@ROWCOUNT = 0
        BEGIN
            RAISERROR('User does not have this role', 16, 1);
            RETURN;
        END
        
        -- Audit log
        INSERT INTO AuditLogs (user_id, action_type, table_affected, record_id, description)
        VALUES (@revoked_by, 'ROLE_REVOKED', 'UserRoles', @user_id,
            'Revoked role "' + @role_name + '" from user "' + @username + '"');
        
        COMMIT TRANSACTION;
        SELECT 'Role revoked successfully' AS message;
        
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

/*
--------------------------------------------------------------------------------
PROCEDURE: sp_AssignPermissionToUser
--------------------------------------------------------------------------------
Purpose: Grant a direct permission to a user (outside of roles)
*/
CREATE OR ALTER PROCEDURE sp_AssignPermissionToUser
    @user_id INT,
    @permission_id INT,
    @granted_by INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    
    BEGIN TRY
        BEGIN TRANSACTION;
        
        -- Verify user exists
        IF NOT EXISTS (SELECT 1 FROM Users WHERE user_id = @user_id)
        BEGIN
            RAISERROR('User not found', 16, 1);
            RETURN;
        END
        
        -- Verify permission exists
        DECLARE @permission_name NVARCHAR(50);
        SELECT @permission_name = permission_name FROM Permissions WHERE permission_id = @permission_id;
        
        IF @permission_name IS NULL
        BEGIN
            RAISERROR('Permission not found', 16, 1);
            RETURN;
        END
        
        -- Check if already granted
        IF EXISTS (SELECT 1 FROM UserPermissions WHERE user_id = @user_id AND permission_id = @permission_id)
        BEGIN
            RAISERROR('User already has this permission', 16, 1);
            RETURN;
        END
        
        -- Grant the permission
        INSERT INTO UserPermissions (user_id, permission_id, granted_by)
        VALUES (@user_id, @permission_id, @granted_by);
        
        -- Audit log
        DECLARE @username NVARCHAR(50);
        SELECT @username = username FROM Users WHERE user_id = @user_id;
        
        INSERT INTO AuditLogs (user_id, action_type, table_affected, record_id, description)
        VALUES (@granted_by, 'PERMISSION_GRANTED', 'UserPermissions', @user_id,
            'Granted permission "' + @permission_name + '" to user "' + @username + '"');
        
        COMMIT TRANSACTION;
        SELECT 'Permission granted successfully' AS message;
        
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

/*
--------------------------------------------------------------------------------
PROCEDURE: sp_RevokePermissionFromUser
--------------------------------------------------------------------------------
Purpose: Remove a direct permission from a user
*/
CREATE OR ALTER PROCEDURE sp_RevokePermissionFromUser
    @user_id INT,
    @permission_id INT,
    @revoked_by INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    
    BEGIN TRY
        BEGIN TRANSACTION;
        
        -- Get details for audit
        DECLARE @username NVARCHAR(50), @permission_name NVARCHAR(50);
        SELECT @username = username FROM Users WHERE user_id = @user_id;
        SELECT @permission_name = permission_name FROM Permissions WHERE permission_id = @permission_id;
        
        -- Remove the permission
        DELETE FROM UserPermissions WHERE user_id = @user_id AND permission_id = @permission_id;
        
        IF @@ROWCOUNT = 0
        BEGIN
            RAISERROR('User does not have this direct permission', 16, 1);
            RETURN;
        END
        
        -- Audit log
        INSERT INTO AuditLogs (user_id, action_type, table_affected, record_id, description)
        VALUES (@revoked_by, 'PERMISSION_REVOKED', 'UserPermissions', @user_id,
            'Revoked permission "' + @permission_name + '" from user "' + @username + '"');
        
        COMMIT TRANSACTION;
        SELECT 'Permission revoked successfully' AS message;
        
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

/*
--------------------------------------------------------------------------------
PROCEDURE: sp_GetUserPermissions
--------------------------------------------------------------------------------
Purpose: Get all permissions for a user (from roles + direct permissions)
This is critical for RBAC - used to check what a user can do
*/
CREATE OR ALTER PROCEDURE sp_GetUserPermissions
    @user_id INT
AS
BEGIN
    SET NOCOUNT ON;
    
    -- Combine permissions from roles and direct user permissions
    SELECT DISTINCT p.permission_id, p.permission_name, p.description,
        CASE 
            WHEN up.user_permission_id IS NOT NULL THEN 'Direct'
            ELSE 'Via Role'
        END AS source
    FROM Permissions p
    -- Permissions from user's roles
    LEFT JOIN RolePermissions rp ON p.permission_id = rp.permission_id
    LEFT JOIN UserRoles ur ON rp.role_id = ur.role_id AND ur.user_id = @user_id
    -- Direct permissions
    LEFT JOIN UserPermissions up ON p.permission_id = up.permission_id AND up.user_id = @user_id
    WHERE ur.user_id IS NOT NULL OR up.user_id IS NOT NULL
    ORDER BY p.permission_name;
END;
GO

/*
--------------------------------------------------------------------------------
PROCEDURE: sp_AuthenticateUser
--------------------------------------------------------------------------------
Purpose: Retrieve user data for authentication (password verified in app layer)
Note: Password comparison is done in Node.js with bcrypt.compare()
*/
CREATE OR ALTER PROCEDURE sp_AuthenticateUser
    @username NVARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;
    
    SELECT 
        u.user_id,
        u.username,
        u.email,
        u.password_hash,
        u.first_name,
        u.last_name,
        u.is_active
    FROM Users u
    WHERE u.username = @username OR u.email = @username;
END;
GO

/*
--------------------------------------------------------------------------------
PROCEDURE: sp_LogAction
--------------------------------------------------------------------------------
Purpose: Create an audit log entry
*/
CREATE OR ALTER PROCEDURE sp_LogAction
    @user_id INT = NULL,
    @action_type NVARCHAR(50),
    @table_affected NVARCHAR(50) = NULL,
    @record_id INT = NULL,
    @old_values NVARCHAR(MAX) = NULL,
    @new_values NVARCHAR(MAX) = NULL,
    @description NVARCHAR(500) = NULL,
    @ip_address NVARCHAR(45) = NULL,
    @user_agent NVARCHAR(255) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    
    INSERT INTO AuditLogs (
        user_id, action_type, table_affected, record_id,
        old_values, new_values, description, ip_address, user_agent
    )
    VALUES (
        @user_id, @action_type, @table_affected, @record_id,
        @old_values, @new_values, @description, @ip_address, @user_agent
    );
    
    SELECT SCOPE_IDENTITY() AS log_id;
END;
GO

/*
--------------------------------------------------------------------------------
PROCEDURE: sp_CreateRole
--------------------------------------------------------------------------------
Purpose: Create a new role
*/
CREATE OR ALTER PROCEDURE sp_CreateRole
    @role_name NVARCHAR(50),
    @description NVARCHAR(255) = NULL,
    @created_by INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    
    BEGIN TRY
        BEGIN TRANSACTION;
        
        -- Validate role name
        IF @role_name IS NULL OR LEN(TRIM(@role_name)) < 2
        BEGIN
            RAISERROR('Role name must be at least 2 characters', 16, 1);
            RETURN;
        END
        
        -- Check for duplicate
        IF EXISTS (SELECT 1 FROM Roles WHERE role_name = @role_name)
        BEGIN
            RAISERROR('Role already exists', 16, 1);
            RETURN;
        END
        
        -- Insert role
        INSERT INTO Roles (role_name, description)
        VALUES (TRIM(@role_name), @description);
        
        DECLARE @new_role_id INT = SCOPE_IDENTITY();
        
        -- Audit log
        INSERT INTO AuditLogs (user_id, action_type, table_affected, record_id, description)
        VALUES (@created_by, 'ROLE_CREATED', 'Roles', @new_role_id, 
            'Created role: ' + @role_name);
        
        COMMIT TRANSACTION;
        SELECT @new_role_id AS role_id, 'Role created successfully' AS message;
        
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

PRINT 'Stored procedures created successfully!';
PRINT 'Next: Run 04-security.sql to set up database-level security';
