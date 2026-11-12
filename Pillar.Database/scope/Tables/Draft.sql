-- Each Pilo scope draft for an intake, kept as numbered versions (handoff 27). ScopeJson is the model's JSON exactly as the
-- API validated it; the web renders it, so its field names stay stable. ImplementationFee, TotalDays and TotalWeeks are
-- copied out of it by scope.usp_Draft_Add for lists and rpt.ScopeIntake. GenerationId is the ai.Generation row (Feature SCOPE).
CREATE TABLE scope.Draft
(
    Id                  INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Draft PRIMARY KEY CLUSTERED,
    PublicId            UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_Draft_PublicId DEFAULT (NEWSEQUENTIALID()),
    TenantId            INT             NOT NULL,
    IntakeId            INT             NOT NULL,
    Version             INT             NOT NULL,
    ScopeJson           NVARCHAR(MAX)   NOT NULL,
    GenerationId        BIGINT          NULL,
    ImplementationFee   DECIMAL(19,2)   NULL,
    TotalDays           DECIMAL(9,2)    NULL,
    TotalWeeks          DECIMAL(9,2)    NULL,
    CreatedAt           DATETIME2(0)    NOT NULL CONSTRAINT DF_Draft_CreatedAt DEFAULT (SYSUTCDATETIME()),
    CreatedBy           INT             NULL CONSTRAINT DF_Draft_CreatedBy DEFAULT (CONVERT(INT, SESSION_CONTEXT(N'UserId'))),
    CONSTRAINT UQ_Draft_PublicId UNIQUE (PublicId),
    CONSTRAINT UQ_Draft_Tenant_Id UNIQUE (TenantId, Id),
    CONSTRAINT UQ_Draft_Intake_Version UNIQUE (TenantId, IntakeId, Version),
    CONSTRAINT FK_Draft_Intake FOREIGN KEY (TenantId, IntakeId) REFERENCES scope.Intake (TenantId, Id),
    CONSTRAINT FK_Draft_Generation FOREIGN KEY (TenantId, GenerationId) REFERENCES ai.Generation (TenantId, Id),
    CONSTRAINT FK_Draft_CreatedBy FOREIGN KEY (TenantId, CreatedBy) REFERENCES sec.AppUser (TenantId, Id),
    CONSTRAINT CK_Draft_ScopeJson CHECK (ISJSON(ScopeJson) = 1),
    CONSTRAINT CK_Draft_Version CHECK (Version >= 1)
);
