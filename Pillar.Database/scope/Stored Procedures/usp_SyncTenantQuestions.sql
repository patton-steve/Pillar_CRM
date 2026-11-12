-- Copies Pillar's scoping question bank (scope.DefaultQuestion) into tenant question lists (handoff 27).
-- Adds missing questions, and brings questions the tenant hasn't edited (IsCustomized = 0) in line with Pillar's wording,
-- options, order and IsActive. Never deletes: answers point at these rows.
-- @TenantId = a tenant: called by sign-up. @TenantId = NULL: every tenant (needs IsPlatformAdmin; the post-deploy does this).
CREATE PROCEDURE scope.usp_SyncTenantQuestions
    @TenantId INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRAN;

    INSERT INTO scope.Question (TenantId, Code, Phase, BranchCode, Section, Text, AnswerType, OptionsJson, SortOrder, IsActive, DefaultId)
    SELECT t.Id, d.Code, d.Phase, d.BranchCode, d.Section, d.Text, d.AnswerType, d.OptionsJson, d.SortOrder, d.IsActive, d.Id
    FROM admin.Tenant AS t
    CROSS JOIN scope.DefaultQuestion AS d
    WHERE (@TenantId IS NULL OR t.Id = @TenantId)
      AND NOT EXISTS (SELECT 1 FROM scope.Question AS x WHERE x.TenantId = t.Id AND (x.DefaultId = d.Id OR x.Code = d.Code));

    UPDATE q
    SET Phase = d.Phase, BranchCode = d.BranchCode, Section = d.Section, Text = d.Text, AnswerType = d.AnswerType,
        OptionsJson = d.OptionsJson, SortOrder = d.SortOrder, IsActive = d.IsActive, ModifiedAt = SYSUTCDATETIME()
    FROM scope.Question AS q
    JOIN scope.DefaultQuestion AS d ON d.Id = q.DefaultId
    WHERE q.IsCustomized = 0 AND (@TenantId IS NULL OR q.TenantId = @TenantId)
      AND EXISTS (SELECT q.Phase, q.BranchCode, q.Section, q.Text, q.AnswerType, q.OptionsJson, q.SortOrder, q.IsActive
                  EXCEPT
                  SELECT d.Phase, d.BranchCode, d.Section, d.Text, d.AnswerType, d.OptionsJson, d.SortOrder, d.IsActive);

    COMMIT;
END;
