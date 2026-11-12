-- A tenant's copy of the scoping question bank (handoff 27), so wording can be edited per tenant later. Seeded from
-- scope.DefaultQuestion by scope.usp_SyncTenantQuestions at sign-up and on every deploy: missing questions are added and
-- rows the tenant hasn't edited (IsCustomized = 0) follow Pillar's wording, options, order and IsActive.
-- Answers point at these rows; a question is retired with IsActive = 0, never deleted.
CREATE TABLE scope.Question
(
    Id              INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Question PRIMARY KEY CLUSTERED,
    TenantId        INT             NOT NULL,
    Code            VARCHAR(20)     NOT NULL,
    Phase           VARCHAR(10)     NOT NULL,
    BranchCode      VARCHAR(30)     NULL,
    Section         NVARCHAR(100)   NOT NULL,
    Text            NVARCHAR(500)   NOT NULL,
    AnswerType      VARCHAR(10)     NOT NULL,
    OptionsJson     NVARCHAR(MAX)   NULL,
    SortOrder       INT             NOT NULL CONSTRAINT DF_Question_SortOrder DEFAULT (0),
    IsActive        BIT             NOT NULL CONSTRAINT DF_Question_IsActive DEFAULT (1),
    DefaultId       INT             NULL,
    IsCustomized    BIT             NOT NULL CONSTRAINT DF_Question_IsCustomized DEFAULT (0),
    CreatedAt       DATETIME2(0)    NOT NULL CONSTRAINT DF_Question_CreatedAt DEFAULT (SYSUTCDATETIME()),
    ModifiedAt      DATETIME2(0)    NULL,
    CONSTRAINT UQ_Question_Tenant_Id UNIQUE (TenantId, Id),
    CONSTRAINT UQ_Question_Tenant_Code UNIQUE (TenantId, Code),
    CONSTRAINT FK_Question_Tenant FOREIGN KEY (TenantId) REFERENCES admin.Tenant (Id),
    CONSTRAINT FK_Question_Default FOREIGN KEY (DefaultId) REFERENCES scope.DefaultQuestion (Id),
    CONSTRAINT CK_Question_Phase CHECK (Phase = 'PRE' OR Phase = 'DISC' OR Phase = 'BRANCH' OR Phase = 'BIZ'),
    CONSTRAINT CK_Question_Branch CHECK ((Phase = 'BRANCH' AND BranchCode IS NOT NULL) OR (Phase <> 'BRANCH' AND BranchCode IS NULL)),
    CONSTRAINT CK_Question_AnswerType CHECK (AnswerType = 'text' OR AnswerType = 'list' OR AnswerType = 'number'
        OR AnswerType = 'pick' OR AnswerType = 'multi' OR AnswerType = 'yesno'),
    CONSTRAINT CK_Question_OptionsJson CHECK (OptionsJson IS NULL OR ISJSON(OptionsJson) = 1)
);
