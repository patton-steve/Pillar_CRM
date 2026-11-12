-- One scope draft for a client (handoff 27): @Version NULL = the latest. Needs scope.view.
CREATE PROCEDURE scope.usp_Draft_Get
    @ClientId   INT,
    @Version    INT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @TenantId INT = CONVERT(INT, SESSION_CONTEXT(N'TenantId')), @UserId INT = CONVERT(INT, SESSION_CONTEXT(N'UserId'));
    IF @TenantId IS NULL OR @UserId IS NULL THROW 52701, N'SESSION_CONTEXT TenantId and UserId must be set.', 1;
    IF NOT EXISTS (SELECT 1 FROM sec.fn_UserHasPermission(@TenantId, @UserId, 'scope.view'))
        THROW 52702, N'You don''t have permission to see scoping.', 1;
    IF NOT EXISTS (SELECT 1 FROM crm.Client WHERE TenantId = @TenantId AND Id = @ClientId AND DeletedAt IS NULL)
        THROW 52703, N'Client not found.', 1;
    IF NOT EXISTS (SELECT 1 FROM scope.Draft AS d JOIN scope.Intake AS i ON i.TenantId = d.TenantId AND i.Id = d.IntakeId
                   WHERE d.TenantId = @TenantId AND i.ClientId = @ClientId AND (@Version IS NULL OR d.Version = @Version))
        THROW 52719, N'Scope draft not found.', 1;

    SELECT TOP (1) d.Version, d.PublicId, d.ScopeJson, d.GenerationId, d.ImplementationFee, d.TotalDays, d.TotalWeeks,
           d.CreatedAt, u.DisplayName AS CreatedByName, c.Name AS ClientName
    FROM scope.Draft AS d
    JOIN scope.Intake AS i ON i.TenantId = d.TenantId AND i.Id = d.IntakeId
    JOIN crm.Client AS c ON c.TenantId = i.TenantId AND c.Id = i.ClientId
    LEFT JOIN sec.AppUser AS u ON u.TenantId = d.TenantId AND u.Id = d.CreatedBy
    WHERE d.TenantId = @TenantId AND i.ClientId = @ClientId AND (@Version IS NULL OR d.Version = @Version)
    ORDER BY d.Version DESC;
END;
