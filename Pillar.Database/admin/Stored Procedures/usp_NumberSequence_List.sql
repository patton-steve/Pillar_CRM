-- Handoff 28, Settings > Projects and Settings > Invoicing: the numbers a tenant can start from (e.g. 1001).
-- One row per editable sequence: what it numbers, the page permission that may change it, the next number, the lowest
-- next number allowed, and how the next one will look. A sequence not used yet shows its defaults (next 1).
-- TASK is one counter shared by every project type prefix; its example uses the tenant's first active prefix.
CREATE PROCEDURE admin.usp_NumberSequence_List
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @TenantId INT = CONVERT(INT, SESSION_CONTEXT(N'TenantId')), @Year SMALLINT, @TaskPrefix VARCHAR(10);
    IF @TenantId IS NULL THROW 52801, N'SESSION_CONTEXT TenantId is not set.', 1;

    EXEC admin.usp_NumberSequence_EnsureTask @TenantId = @TenantId;

    SELECT @Year = YEAR(SYSUTCDATETIME() AT TIME ZONE 'UTC' AT TIME ZONE t.TimeZoneId) FROM admin.Tenant AS t WHERE t.Id = @TenantId;
    SELECT TOP (1) @TaskPrefix = KeyPrefix FROM lkp.ProjectType WHERE TenantId = @TenantId AND IsActive = 1 ORDER BY IsDefault DESC, SortOrder, Id;

    WITH k AS (
        SELECT * FROM (VALUES
            ('TASK',       N'Task keys',        'settings.projects',  1, N'One counter for every project type, so DEV-1001 is followed by PM-1002.'),
            ('PROJECT',    N'Project codes',    'settings.projects',  2, N'Used when a new project is saved without a code.'),
            ('INVOICE',    N'Invoice numbers',  'settings.invoicing', 3, N'Assigned when an invoice is issued.'),
            ('CREDITMEMO', N'Credit memos',     'settings.invoicing', 4, NULL),
            ('BILL',       N'Vendor bills',     'settings.invoicing', 5, NULL),
            ('EXPENSE',    N'Expense reports',  'settings.invoicing', 6, NULL)
        ) AS v (SequenceKey, Label, PermissionCode, SortOrder, Hint)
    ), s AS (
        SELECT k.SequenceKey, k.Label, k.PermissionCode, k.SortOrder, k.Hint,
               CASE WHEN k.SequenceKey = 'TASK' THEN CONVERT(NVARCHAR(20), @TaskPrefix + '-')
                    ELSE COALESCE(n.Prefix, CASE k.SequenceKey WHEN 'BILL' THEN N'BILL-' WHEN 'EXPENSE' THEN N'EXP-' END) END AS ShownPrefix,
               ISNULL(n.IncludeYear, 0) AS IncludeYear, ISNULL(n.PadLength, 0) AS PadLength,
               CASE WHEN n.ResetPolicy = 'YEARLY' AND n.CurrentYear <> @Year THEN 1 ELSE ISNULL(n.NextValue, 1) END AS NextValue,
               CASE WHEN k.SequenceKey = 'TASK'
                    THEN ISNULL((SELECT MAX(t.TaskNumber) FROM crm.ClientTask AS t WHERE t.TenantId = @TenantId), 0) + 1
                    WHEN n.ResetPolicy = 'YEARLY' AND n.CurrentYear <> @Year THEN 1
                    ELSE ISNULL(n.NextValue, 1) END AS MinNextValue
        FROM k
        LEFT JOIN admin.NumberSequence AS n ON n.TenantId = @TenantId AND n.SequenceKey = k.SequenceKey
    )
    SELECT SequenceKey, Label, PermissionCode, Hint, NextValue, MinNextValue,
           CONCAT(ShownPrefix, CASE WHEN IncludeYear = 1 THEN CONCAT(@Year, '-') END,
                  CASE WHEN LEN(NextValue) < PadLength THEN RIGHT(REPLICATE('0', PadLength) + CONVERT(VARCHAR(10), NextValue), PadLength)
                       ELSE CONVERT(VARCHAR(10), NextValue) END) AS NextExample,
           SortOrder
    FROM s
    ORDER BY SortOrder;
END;
