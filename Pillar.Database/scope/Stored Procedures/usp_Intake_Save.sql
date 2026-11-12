-- Saves a scoping intake's header (handoff 27): stage, fit scores, branch overrides and pricing. Every field is passed (the
-- API merges a PATCH over the current values); @RowVer must match the row, or someone else saved first.
--   @BranchOverrideJson  NULL, or a JSON object of ScopeBranch code -> true/false, e.g. {"crm": true, "ats": false}
--   @HostingCode         NULL = use their answer to P1.32
-- Returns the new RowVer and ModifiedAt. Needs scope.edit.
CREATE PROCEDURE scope.usp_Intake_Save
    @ClientId           INT,
    @RowVer             BINARY(8),
    @StageCode          VARCHAR(30),
    @FitTemplate        TINYINT = NULL,
    @FitBudget          TINYINT = NULL,
    @FitDecisionMaker   TINYINT = NULL,
    @FitTimeline        TINYINT = NULL,
    @FitOngoing         TINYINT = NULL,
    @BranchOverrideJson NVARCHAR(MAX) = NULL,
    @DayRate            DECIMAL(19,2) = NULL,
    @ContingencyPct     DECIMAL(5,2) = NULL,
    @HostingCode        VARCHAR(30) = NULL,
    @SupportTierCode    VARCHAR(30) = NULL,
    @SupportMonthly     DECIMAL(19,2) = NULL,
    @PricingNotes       NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @TenantId INT = CONVERT(INT, SESSION_CONTEXT(N'TenantId')), @UserId INT = CONVERT(INT, SESSION_CONTEXT(N'UserId')),
            @IntakeId INT, @Now DATETIME2(0) = SYSUTCDATETIME();
    IF @TenantId IS NULL OR @UserId IS NULL THROW 52701, N'SESSION_CONTEXT TenantId and UserId must be set.', 1;
    IF NOT EXISTS (SELECT 1 FROM sec.fn_UserHasPermission(@TenantId, @UserId, 'scope.edit'))
        THROW 52704, N'You don''t have permission to edit scoping.', 1;
    SELECT @IntakeId = i.Id FROM scope.Intake AS i
    JOIN crm.Client AS c ON c.TenantId = i.TenantId AND c.Id = i.ClientId AND c.DeletedAt IS NULL
    WHERE i.TenantId = @TenantId AND i.ClientId = @ClientId;
    IF @IntakeId IS NULL THROW 52703, N'Client not found.', 1;
    IF @RowVer IS NULL THROW 52705, N'RowVer is required.', 1;

    IF NOT EXISTS (SELECT 1 FROM lkp.SystemCode WHERE LookupName = 'ScopeStage' AND SystemCode = @StageCode)
        THROW 52706, N'The stage is not valid.', 1;
    IF @SupportTierCode IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM lkp.SystemCode WHERE LookupName = 'ScopeSupportTier' AND SystemCode = @SupportTierCode)
        THROW 52707, N'The support tier is not valid.', 1;
    IF @HostingCode IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM lkp.SystemCode WHERE LookupName = 'ScopeHosting' AND SystemCode = @HostingCode)
        THROW 52708, N'The hosting choice is not valid.', 1;
    IF @FitTemplate > 2 OR @FitBudget > 2 OR @FitDecisionMaker > 2 OR @FitTimeline > 2 OR @FitOngoing > 2
        THROW 52709, N'Fit scores must be 0, 1 or 2.', 1;
    SET @BranchOverrideJson = NULLIF(LTRIM(RTRIM(@BranchOverrideJson)), N'');
    IF @BranchOverrideJson = N'{}' SET @BranchOverrideJson = NULL;
    IF @BranchOverrideJson IS NOT NULL
       AND (ISJSON(@BranchOverrideJson) = 0 OR LEFT(@BranchOverrideJson, 1) <> N'{'
            OR EXISTS (SELECT 1 FROM OPENJSON(@BranchOverrideJson) AS j
                       WHERE j.type <> 3
                          OR NOT EXISTS (SELECT 1 FROM lkp.SystemCode AS b WHERE b.LookupName = 'ScopeBranch' AND b.SystemCode = j.[key] COLLATE DATABASE_DEFAULT)))
        THROW 52710, N'Branch overrides must be a JSON object of branch code to true or false.', 1;
    IF @DayRate < 0 OR @SupportMonthly < 0 OR @ContingencyPct < 0 OR @ContingencyPct > 100
        THROW 52711, N'Prices must be positive and contingency must be between 0 and 100.', 1;

    UPDATE scope.Intake
    SET StageChangedAt = IIF(StageCode = @StageCode, StageChangedAt, @Now), StageCode = @StageCode,
        FitTemplate = @FitTemplate, FitBudget = @FitBudget, FitDecisionMaker = @FitDecisionMaker, FitTimeline = @FitTimeline,
        FitOngoing = @FitOngoing, BranchOverrideJson = @BranchOverrideJson, DayRate = @DayRate, ContingencyPct = @ContingencyPct,
        HostingCode = @HostingCode, SupportTierCode = @SupportTierCode, SupportMonthly = @SupportMonthly,
        PricingNotes = NULLIF(@PricingNotes, N''), ModifiedAt = @Now, ModifiedBy = @UserId
    WHERE TenantId = @TenantId AND Id = @IntakeId AND RowVer = @RowVer;
    IF @@ROWCOUNT = 0
        THROW 52712, N'Someone else saved this scoping intake first. Reload to see their changes.', 1;

    SELECT RowVer, ModifiedAt FROM scope.Intake WHERE TenantId = @TenantId AND Id = @IntakeId;
END;
