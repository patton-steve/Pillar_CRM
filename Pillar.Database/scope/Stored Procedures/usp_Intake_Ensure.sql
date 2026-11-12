-- Internal (handoff 27): the client's scoping intake id, creating the intake (stage INQUIRY) if it has none yet.
-- Callers check the permission and that the client exists. Safe when two sessions open the tab at once.
CREATE PROCEDURE scope.usp_Intake_Ensure
    @ClientId   INT,
    @IntakeId   INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @TenantId INT = CONVERT(INT, SESSION_CONTEXT(N'TenantId')), @UserId INT = CONVERT(INT, SESSION_CONTEXT(N'UserId'));
    IF @TenantId IS NULL THROW 52701, N'SESSION_CONTEXT TenantId and UserId must be set.', 1;

    BEGIN TRAN;
    SELECT @IntakeId = Id FROM scope.Intake WITH (UPDLOCK, HOLDLOCK) WHERE TenantId = @TenantId AND ClientId = @ClientId;
    IF @IntakeId IS NULL
    BEGIN
        INSERT INTO scope.Intake (TenantId, ClientId, StageCode, ContingencyPct, SupportTierCode, StageChangedAt, CreatedBy)
        VALUES (@TenantId, @ClientId, 'INQUIRY', 20, 'STANDARD', SYSUTCDATETIME(), @UserId);
        SET @IntakeId = SCOPE_IDENTITY();
    END;
    COMMIT;
END;
