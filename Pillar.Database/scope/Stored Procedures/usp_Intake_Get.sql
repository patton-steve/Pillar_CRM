-- A client's scoping intake (handoff 27): creates it on first open. Needs scope.view.
-- Result sets:
--   1) the header: stage, fit scores and total, branch overrides, pricing, counts, RowVer (send it back to usp_Intake_Save)
--   2) the answers: question Code, ValueText (a JSON array for multi questions), Notes, who and when
--   3) the latest draft (none yet = no row)
-- The open branches and per-step progress are worked out by the API from the answers (services/scope.py).
CREATE PROCEDURE scope.usp_Intake_Get
    @ClientId   INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @TenantId INT = CONVERT(INT, SESSION_CONTEXT(N'TenantId')), @UserId INT = CONVERT(INT, SESSION_CONTEXT(N'UserId')),
            @IntakeId INT;
    IF @TenantId IS NULL OR @UserId IS NULL THROW 52701, N'SESSION_CONTEXT TenantId and UserId must be set.', 1;
    IF NOT EXISTS (SELECT 1 FROM sec.fn_UserHasPermission(@TenantId, @UserId, 'scope.view'))
        THROW 52702, N'You don''t have permission to see scoping.', 1;
    IF NOT EXISTS (SELECT 1 FROM crm.Client WHERE TenantId = @TenantId AND Id = @ClientId AND DeletedAt IS NULL)
        THROW 52703, N'Client not found.', 1;

    EXEC scope.usp_Intake_Ensure @ClientId = @ClientId, @IntakeId = @IntakeId OUTPUT;

    SELECT i.Id AS IntakeId, i.PublicId, c.PublicId AS ClientPublicId, c.Name AS ClientName, cs.SystemCode AS ClientStatusCode,
           i.StageCode, st.Description AS StageLabel, i.StageChangedAt,
           i.FitTemplate, i.FitBudget, i.FitDecisionMaker, i.FitTimeline, i.FitOngoing,
           CONVERT(INT, ISNULL(i.FitTemplate, 0) + ISNULL(i.FitBudget, 0) + ISNULL(i.FitDecisionMaker, 0) + ISNULL(i.FitTimeline, 0)
               + ISNULL(i.FitOngoing, 0)) AS FitTotal,
           IIF(i.FitTemplate IS NULL, 0, 1) + IIF(i.FitBudget IS NULL, 0, 1) + IIF(i.FitDecisionMaker IS NULL, 0, 1)
               + IIF(i.FitTimeline IS NULL, 0, 1) + IIF(i.FitOngoing IS NULL, 0, 1) AS FitScored,
           i.BranchOverrideJson, i.DayRate, i.ContingencyPct, i.HostingCode, i.SupportTierCode, i.SupportMonthly, i.PricingNotes,
           i.CreatedAt, i.ModifiedAt, mu.DisplayName AS ModifiedByName, i.RowVer,
           a.AnsweredCount, a.LastAnswerAt, d.DraftCount
    FROM scope.Intake AS i
    JOIN crm.Client AS c ON c.TenantId = i.TenantId AND c.Id = i.ClientId
    JOIN lkp.ClientStatus AS cs ON cs.TenantId = c.TenantId AND cs.Id = c.ClientStatusId
    LEFT JOIN lkp.SystemCode AS st ON st.LookupName = 'ScopeStage' AND st.SystemCode = i.StageCode
    LEFT JOIN sec.AppUser AS mu ON mu.TenantId = i.TenantId AND mu.Id = i.ModifiedBy
    OUTER APPLY (SELECT COUNT(CASE WHEN x.ValueText IS NOT NULL THEN 1 END) AS AnsweredCount, MAX(x.ModifiedAt) AS LastAnswerAt
                 FROM scope.Answer AS x WHERE x.TenantId = i.TenantId AND x.IntakeId = i.Id) AS a
    OUTER APPLY (SELECT COUNT(*) AS DraftCount FROM scope.Draft AS y WHERE y.TenantId = i.TenantId AND y.IntakeId = i.Id) AS d
    WHERE i.TenantId = @TenantId AND i.Id = @IntakeId;

    SELECT q.Code, a.ValueText, a.Notes, a.ModifiedAt, u.DisplayName AS ModifiedByName
    FROM scope.Answer AS a
    JOIN scope.Question AS q ON q.TenantId = a.TenantId AND q.Id = a.QuestionId
    LEFT JOIN sec.AppUser AS u ON u.TenantId = a.TenantId AND u.Id = a.ModifiedBy
    WHERE a.TenantId = @TenantId AND a.IntakeId = @IntakeId
    ORDER BY q.Code;

    SELECT TOP (1) d.Version, d.PublicId, d.ScopeJson, d.GenerationId, d.ImplementationFee, d.TotalDays, d.TotalWeeks,
           d.CreatedAt, u.DisplayName AS CreatedByName
    FROM scope.Draft AS d
    LEFT JOIN sec.AppUser AS u ON u.TenantId = d.TenantId AND u.Id = d.CreatedBy
    WHERE d.TenantId = @TenantId AND d.IntakeId = @IntakeId
    ORDER BY d.Version DESC;
END;
