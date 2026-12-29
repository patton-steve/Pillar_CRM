-- Handoff 28: task keys share one tenant-wide counter, 'TASK' (DEV-1001, then PM-1002), instead of one per prefix.
-- Creates the 'TASK' row on first need, starting after the highest task number the tenant has used under any prefix,
-- so tenants that numbered per prefix before never get a duplicate. The old 'TASK:<prefix>' rows are left unused.
CREATE PROCEDURE admin.usp_NumberSequence_EnsureTask
    @TenantId   INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF EXISTS (SELECT 1 FROM admin.NumberSequence WHERE TenantId = @TenantId AND SequenceKey = 'TASK') RETURN;

    BEGIN TRAN;
    INSERT INTO admin.NumberSequence (TenantId, SequenceKey, NextValue, ModifiedAt)
    SELECT @TenantId, 'TASK', ISNULL((SELECT MAX(t.TaskNumber) FROM crm.ClientTask AS t WHERE t.TenantId = @TenantId), 0) + 1,
           SYSUTCDATETIME()
    WHERE NOT EXISTS (SELECT 1 FROM admin.NumberSequence WITH (UPDLOCK, HOLDLOCK) WHERE TenantId = @TenantId AND SequenceKey = 'TASK');
    COMMIT;
END;
