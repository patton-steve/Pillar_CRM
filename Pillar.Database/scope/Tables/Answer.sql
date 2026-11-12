-- One row per answered scoping question (handoff 27). ValueText holds the answer as typed; for a multi question it is a JSON
-- array of the picked options. A save that leaves both the value and the notes empty deletes the row
-- (scope.usp_Answer_Upsert), so a row with a non-empty ValueText is an answered question.
CREATE TABLE scope.Answer
(
    Id              INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Answer PRIMARY KEY CLUSTERED,
    TenantId        INT             NOT NULL,
    IntakeId        INT             NOT NULL,
    QuestionId      INT             NOT NULL,
    ValueText       NVARCHAR(MAX)   NULL,
    Notes           NVARCHAR(MAX)   NULL,
    ModifiedAt      DATETIME2(0)    NOT NULL CONSTRAINT DF_Answer_ModifiedAt DEFAULT (SYSUTCDATETIME()),
    ModifiedBy      INT             NULL CONSTRAINT DF_Answer_ModifiedBy DEFAULT (CONVERT(INT, SESSION_CONTEXT(N'UserId'))),
    CONSTRAINT UQ_Answer_Tenant_Id UNIQUE (TenantId, Id),
    CONSTRAINT UQ_Answer_Intake_Question UNIQUE (TenantId, IntakeId, QuestionId),
    CONSTRAINT FK_Answer_Intake FOREIGN KEY (TenantId, IntakeId) REFERENCES scope.Intake (TenantId, Id),
    CONSTRAINT FK_Answer_Question FOREIGN KEY (TenantId, QuestionId) REFERENCES scope.Question (TenantId, Id),
    CONSTRAINT FK_Answer_ModifiedBy FOREIGN KEY (TenantId, ModifiedBy) REFERENCES sec.AppUser (TenantId, Id)
);
