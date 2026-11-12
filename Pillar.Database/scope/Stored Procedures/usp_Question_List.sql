-- The session tenant's active scoping questions in order (handoff 27), then the scoping code lists the UI needs.
-- Result sets: 1) questions; 2) codes (LookupName ScopeStage, ScopeSupportTier, ScopeHosting, ScopeBranch; Description is
-- the label). Needs scope.view.
CREATE PROCEDURE scope.usp_Question_List
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @TenantId INT = CONVERT(INT, SESSION_CONTEXT(N'TenantId')), @UserId INT = CONVERT(INT, SESSION_CONTEXT(N'UserId'));
    IF @TenantId IS NULL OR @UserId IS NULL THROW 52701, N'SESSION_CONTEXT TenantId and UserId must be set.', 1;
    IF NOT EXISTS (SELECT 1 FROM sec.fn_UserHasPermission(@TenantId, @UserId, 'scope.view'))
        THROW 52702, N'You don''t have permission to see scoping.', 1;

    SELECT q.Id AS QuestionId, q.Code, q.Phase, q.BranchCode, q.Section, q.Text, q.AnswerType, q.OptionsJson, q.SortOrder
    FROM scope.Question AS q
    LEFT JOIN lkp.SystemCode AS b ON b.LookupName = 'ScopeBranch' AND b.SystemCode = q.BranchCode
    WHERE q.TenantId = @TenantId AND q.IsActive = 1
    ORDER BY CASE q.Phase WHEN 'PRE' THEN 1 WHEN 'DISC' THEN 2 WHEN 'BRANCH' THEN 3 ELSE 4 END, b.SortOrder, q.SortOrder, q.Code;

    SELECT LookupName, SystemCode AS Code, Description AS Label, SortOrder
    FROM lkp.SystemCode
    WHERE LookupName IN ('ScopeStage', 'ScopeSupportTier', 'ScopeHosting', 'ScopeBranch')
    ORDER BY LookupName, SortOrder;
END;
