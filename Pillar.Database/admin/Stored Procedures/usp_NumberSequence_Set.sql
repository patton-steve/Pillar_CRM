-- Handoff 28: sets the next number a sequence hands out, e.g. 1001 for invoices or task keys.
-- Needs the sequence's page permission (settings.projects for TASK/PROJECT, settings.invoicing for the rest).
-- Never lower than a number already handed out, so keys and invoice numbers can't repeat: for TASK, above the highest
-- task number under any prefix; for the others, not below the current next number. Audited.
CREATE PROCEDURE admin.usp_NumberSequence_Set
    @SequenceKey    VARCHAR(30),
    @NextValue      INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @TenantId INT = CONVERT(INT, SESSION_CONTEXT(N'TenantId')),
            @UserId   INT = CONVERT(INT, SESSION_CONTEXT(N'UserId')),
            @IsAdmin  BIT = ISNULL(CONVERT(BIT, SESSION_CONTEXT(N'IsPlatformAdmin')), 0),
            @Permission VARCHAR(50), @Year SMALLINT, @Min INT, @Old INT, @Msg NVARCHAR(400), @Change NVARCHAR(400), @Summary NVARCHAR(400);
    IF @TenantId IS NULL OR @UserId IS NULL THROW 52802, N'SESSION_CONTEXT TenantId and UserId must be set.', 1;

    SET @Permission = CASE @SequenceKey WHEN 'TASK' THEN 'settings.projects' WHEN 'PROJECT' THEN 'settings.projects'
                                        WHEN 'INVOICE' THEN 'settings.invoicing' WHEN 'CREDITMEMO' THEN 'settings.invoicing'
                                        WHEN 'BILL' THEN 'settings.invoicing' WHEN 'EXPENSE' THEN 'settings.invoicing' END;
    IF @Permission IS NULL THROW 52803, N'Unknown number sequence.', 1;
    IF @IsAdmin = 0 AND NOT EXISTS (SELECT 1 FROM sec.fn_UserHasPermission(@TenantId, @UserId, @Permission))
        THROW 52804, N'You don''t have permission to change this numbering.', 1;
    IF @NextValue IS NULL OR @NextValue < 1 OR @NextValue > 999999999
        THROW 52805, N'The next number must be at least 1 and at most 999,999,999.', 1;

    IF @SequenceKey = 'TASK' EXEC admin.usp_NumberSequence_EnsureTask @TenantId = @TenantId;
    SELECT @Year = YEAR(SYSUTCDATETIME() AT TIME ZONE 'UTC' AT TIME ZONE t.TimeZoneId) FROM admin.Tenant AS t WHERE t.Id = @TenantId;

    BEGIN TRAN;

    SELECT @Old = CASE WHEN ResetPolicy = 'YEARLY' AND CurrentYear <> @Year THEN 1 ELSE NextValue END
    FROM admin.NumberSequence WITH (UPDLOCK, HOLDLOCK) WHERE TenantId = @TenantId AND SequenceKey = @SequenceKey;

    SET @Min = CASE WHEN @SequenceKey = 'TASK'
                    THEN ISNULL((SELECT MAX(t.TaskNumber) FROM crm.ClientTask AS t WHERE t.TenantId = @TenantId), 0) + 1
                    ELSE ISNULL(@Old, 1) END;
    IF @NextValue < @Min
    BEGIN
        SET @Msg = CONCAT(N'The next number can''t be lower than ', @Min, N', or it would repeat a number already used.');
        THROW 52806, @Msg, 1;
    END;

    IF @Old IS NULL
        INSERT INTO admin.NumberSequence (TenantId, SequenceKey, Prefix, NextValue, CurrentYear, ModifiedAt)
        VALUES (@TenantId, @SequenceKey, CASE @SequenceKey WHEN 'BILL' THEN N'BILL-' WHEN 'EXPENSE' THEN N'EXP-' END,
                @NextValue, @Year, SYSUTCDATETIME());
    ELSE
        UPDATE admin.NumberSequence
        SET NextValue = @NextValue, CurrentYear = @Year, ModifiedAt = SYSUTCDATETIME()
        WHERE TenantId = @TenantId AND SequenceKey = @SequenceKey;

    SELECT @Change = (SELECT N'NextValue' AS field, ISNULL(@Old, 1) AS [from], @NextValue AS [to] FOR JSON PATH),
           @Summary = CONCAT(N'Set the next ', @SequenceKey, N' number to ', @NextValue);
    SET @Permission = REPLACE(@Permission, 'settings.', '');
    EXEC admin.usp_Audit_Write @Area = @Permission, @EntityType = 'NUMBER_SEQUENCE', @EntityKey = @SequenceKey,
         @Action = 'UPDATE', @Summary = @Summary, @ChangeJson = @Change, @TenantId = @TenantId;

    COMMIT;
END;
