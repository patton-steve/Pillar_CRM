-- Saves a Pilo scope draft as the client's next version (handoff 27). The API calls it after it validated the model's JSON
-- and logged the call (ai.Generation, Feature SCOPE). Copies the fee, total days and weeks out of the JSON for lists and
-- rpt.ScopeIntake, and moves an intake still in Inquiry or Discovery to Proposal. Needs scope.draft.
CREATE PROCEDURE scope.usp_Draft_Add
    @ClientId       INT,
    @ScopeJson      NVARCHAR(MAX),
    @GenerationId   BIGINT = NULL,
    @Version        INT = NULL OUTPUT,
    @DraftId        INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @TenantId INT = CONVERT(INT, SESSION_CONTEXT(N'TenantId')), @UserId INT = CONVERT(INT, SESSION_CONTEXT(N'UserId')),
            @IntakeId INT, @Now DATETIME2(0) = SYSUTCDATETIME();
    IF @TenantId IS NULL OR @UserId IS NULL THROW 52701, N'SESSION_CONTEXT TenantId and UserId must be set.', 1;
    IF NOT EXISTS (SELECT 1 FROM sec.fn_UserHasPermission(@TenantId, @UserId, 'scope.draft'))
        THROW 52716, N'You don''t have permission to draft scopes with Pilo.', 1;
    IF NOT EXISTS (SELECT 1 FROM crm.Client WHERE TenantId = @TenantId AND Id = @ClientId AND DeletedAt IS NULL)
        THROW 52703, N'Client not found.', 1;
    IF @ScopeJson IS NULL OR ISJSON(@ScopeJson) = 0 OR LEFT(LTRIM(@ScopeJson), 1) <> N'{'
        THROW 52717, N'The scope must be a JSON object.', 1;
    IF @GenerationId IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM ai.Generation WHERE TenantId = @TenantId AND Id = @GenerationId AND Feature = 'SCOPE')
        THROW 52718, N'The generation is not a valid scope draft call.', 1;

    BEGIN TRAN;
    EXEC scope.usp_Intake_Ensure @ClientId = @ClientId, @IntakeId = @IntakeId OUTPUT;

    SELECT @Version = ISNULL(MAX(Version), 0) + 1
    FROM scope.Draft WITH (UPDLOCK, HOLDLOCK) WHERE TenantId = @TenantId AND IntakeId = @IntakeId;

    INSERT INTO scope.Draft (TenantId, IntakeId, Version, ScopeJson, GenerationId, ImplementationFee, TotalDays, TotalWeeks, CreatedAt, CreatedBy)
    VALUES (@TenantId, @IntakeId, @Version, @ScopeJson, @GenerationId,
            TRY_CAST(TRY_CAST(JSON_VALUE(@ScopeJson, '$.estimate.implementationFee') AS FLOAT) AS DECIMAL(19,2)),
            TRY_CAST(TRY_CAST(JSON_VALUE(@ScopeJson, '$.estimate.totalDays') AS FLOAT) AS DECIMAL(9,2)),
            TRY_CAST(TRY_CAST(JSON_VALUE(@ScopeJson, '$.totalWeeks') AS FLOAT) AS DECIMAL(9,2)),
            @Now, @UserId);
    SET @DraftId = SCOPE_IDENTITY();

    UPDATE scope.Intake SET StageCode = 'PROPOSAL', StageChangedAt = @Now, ModifiedAt = @Now, ModifiedBy = @UserId
    WHERE TenantId = @TenantId AND Id = @IntakeId AND (StageCode = 'INQUIRY' OR StageCode = 'DISCOVERY');
    COMMIT;
END;
