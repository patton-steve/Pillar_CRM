-- A client's scope draft versions, newest first (handoff 27): number, date, author, fee, days and weeks. Needs scope.view.
CREATE PROCEDURE scope.usp_Draft_List
    @ClientId   INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @TenantId INT = CONVERT(INT, SESSION_CONTEXT(N'TenantId')), @UserId INT = CONVERT(INT, SESSION_CONTEXT(N'UserId'));
    IF @TenantId IS NULL OR @UserId IS NULL THROW 52701, N'SESSION_CONTEXT TenantId and UserId must be set.', 1;
    IF NOT EXISTS (SELECT 1 FROM sec.fn_UserHasPermission(@TenantId, @UserId, 'scope.view'))
        THROW 52702, N'You don''t have permission to see scoping.', 1;
    IF NOT EXISTS (SELECT 1 FROM crm.Client WHERE TenantId = @TenantId AND Id = @ClientId AND DeletedAt IS NULL)
        THROW 52703, N'Client not found.', 1;

    SELECT d.Version, d.PublicId, d.ImplementationFee, d.TotalDays, d.TotalWeeks, d.CreatedAt, u.DisplayName AS CreatedByName,
           d.GenerationId
    FROM scope.Draft AS d
    JOIN scope.Intake AS i ON i.TenantId = d.TenantId AND i.Id = d.IntakeId
    LEFT JOIN sec.AppUser AS u ON u.TenantId = d.TenantId AND u.Id = d.CreatedBy
    WHERE d.TenantId = @TenantId AND i.ClientId = @ClientId
    ORDER BY d.Version DESC;
END;
