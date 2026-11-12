-- Every scoping intake for the Scoping page (handoff 27), most recently active first: client, stage, fit score, answered
-- count and the latest draft's fee. @StageCode filters to one stage. Needs scope.view.
CREATE PROCEDURE scope.usp_Intake_List
    @StageCode  VARCHAR(30) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @TenantId INT = CONVERT(INT, SESSION_CONTEXT(N'TenantId')), @UserId INT = CONVERT(INT, SESSION_CONTEXT(N'UserId'));
    IF @TenantId IS NULL OR @UserId IS NULL THROW 52701, N'SESSION_CONTEXT TenantId and UserId must be set.', 1;
    IF NOT EXISTS (SELECT 1 FROM sec.fn_UserHasPermission(@TenantId, @UserId, 'scope.view'))
        THROW 52702, N'You don''t have permission to see scoping.', 1;

    SELECT i.PublicId, c.PublicId AS ClientPublicId, c.ClientCode, c.Name AS ClientName, cs.SystemCode AS ClientStatusCode,
           i.StageCode, st.Description AS StageLabel, i.StageChangedAt,
           CONVERT(INT, ISNULL(i.FitTemplate, 0) + ISNULL(i.FitBudget, 0) + ISNULL(i.FitDecisionMaker, 0) + ISNULL(i.FitTimeline, 0)
               + ISNULL(i.FitOngoing, 0)) AS FitTotal,
           IIF(i.FitTemplate IS NULL, 0, 1) + IIF(i.FitBudget IS NULL, 0, 1) + IIF(i.FitDecisionMaker IS NULL, 0, 1)
               + IIF(i.FitTimeline IS NULL, 0, 1) + IIF(i.FitOngoing IS NULL, 0, 1) AS FitScored,
           a.AnsweredCount, d.DraftCount, d.LatestDraftAt, ld.ImplementationFee, ld.TotalDays, i.CreatedAt,
           (SELECT MAX(v) FROM (VALUES (i.CreatedAt), (i.ModifiedAt), (a.LastAnswerAt), (d.LatestDraftAt)) AS m (v)) AS LastActivityAt
    FROM scope.Intake AS i
    JOIN crm.Client AS c ON c.TenantId = i.TenantId AND c.Id = i.ClientId AND c.DeletedAt IS NULL
    JOIN lkp.ClientStatus AS cs ON cs.TenantId = c.TenantId AND cs.Id = c.ClientStatusId
    LEFT JOIN lkp.SystemCode AS st ON st.LookupName = 'ScopeStage' AND st.SystemCode = i.StageCode
    OUTER APPLY (SELECT COUNT(CASE WHEN x.ValueText IS NOT NULL THEN 1 END) AS AnsweredCount, MAX(x.ModifiedAt) AS LastAnswerAt
                 FROM scope.Answer AS x WHERE x.TenantId = i.TenantId AND x.IntakeId = i.Id) AS a
    OUTER APPLY (SELECT COUNT(*) AS DraftCount, MAX(y.CreatedAt) AS LatestDraftAt
                 FROM scope.Draft AS y WHERE y.TenantId = i.TenantId AND y.IntakeId = i.Id) AS d
    OUTER APPLY (SELECT TOP (1) z.ImplementationFee, z.TotalDays
                 FROM scope.Draft AS z WHERE z.TenantId = i.TenantId AND z.IntakeId = i.Id ORDER BY z.Version DESC) AS ld
    WHERE i.TenantId = @TenantId AND (@StageCode IS NULL OR i.StageCode = @StageCode)
    ORDER BY LastActivityAt DESC;
END;
