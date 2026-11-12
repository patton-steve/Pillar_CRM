-- Saves a batch of scoping answers for a client (handoff 27), so one autosave is one call. Creates the intake if needed.
--   @AnswersJson  [{"code": "P0.12", "value": "[\"Time entry\"]", "notes": null}, ...]
--                 value is the answer as text; for a multi question it is a JSON array (as a string) of the picked options.
-- Blank values (and "[]" for multi) count as unanswered; a question left with no value and no notes loses its row.
-- When a code appears twice in one batch, the last one wins. Doesn't change the intake row (and its RowVer), so answer
-- saves never conflict with header saves. Needs scope.edit.
CREATE PROCEDURE scope.usp_Answer_Upsert
    @ClientId       INT,
    @AnswersJson    NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @TenantId INT = CONVERT(INT, SESSION_CONTEXT(N'TenantId')), @UserId INT = CONVERT(INT, SESSION_CONTEXT(N'UserId')),
            @IntakeId INT, @Now DATETIME2(0) = SYSUTCDATETIME();
    IF @TenantId IS NULL OR @UserId IS NULL THROW 52701, N'SESSION_CONTEXT TenantId and UserId must be set.', 1;
    IF NOT EXISTS (SELECT 1 FROM sec.fn_UserHasPermission(@TenantId, @UserId, 'scope.edit'))
        THROW 52704, N'You don''t have permission to edit scoping.', 1;
    IF NOT EXISTS (SELECT 1 FROM crm.Client WHERE TenantId = @TenantId AND Id = @ClientId AND DeletedAt IS NULL)
        THROW 52703, N'Client not found.', 1;
    IF @AnswersJson IS NULL OR ISJSON(@AnswersJson) = 0 OR LEFT(LTRIM(@AnswersJson), 1) <> N'['
        THROW 52713, N'Answers must be a JSON array of {code, value, notes}.', 1;

    CREATE TABLE #a (Code VARCHAR(20) COLLATE DATABASE_DEFAULT NOT NULL PRIMARY KEY, ValueText NVARCHAR(MAX) NULL,
                     Notes NVARCHAR(MAX) NULL, QuestionId INT NULL, AnswerType VARCHAR(10) NULL);
    INSERT INTO #a (Code, ValueText, Notes)
    SELECT x.Code, x.ValueText, x.Notes
    FROM (SELECT LTRIM(RTRIM(v.code)) AS Code,
                 CASE WHEN LTRIM(RTRIM(v.value)) = N'' OR REPLACE(v.value, N' ', N'') = N'[]' THEN NULL ELSE v.value END AS ValueText,
                 CASE WHEN LTRIM(RTRIM(v.notes)) = N'' THEN NULL ELSE v.notes END AS Notes,
                 ROW_NUMBER() OVER (PARTITION BY LTRIM(RTRIM(v.code)) ORDER BY CONVERT(INT, r.[key]) DESC) AS Pick
          FROM OPENJSON(@AnswersJson) AS r
          CROSS APPLY OPENJSON(r.value) WITH (code VARCHAR(20) '$.code', value NVARCHAR(MAX) '$.value', notes NVARCHAR(MAX) '$.notes') AS v
          WHERE r.type = 5) AS x
    WHERE x.Pick = 1 AND x.Code IS NOT NULL;

    UPDATE a SET QuestionId = q.Id, AnswerType = q.AnswerType
    FROM #a AS a JOIN scope.Question AS q ON q.TenantId = @TenantId AND q.Code = a.Code;
    IF EXISTS (SELECT 1 FROM #a WHERE QuestionId IS NULL)
        THROW 52714, N'A question code in the answers is not valid.', 1;
    IF EXISTS (SELECT 1 FROM #a WHERE AnswerType = 'multi' AND ValueText IS NOT NULL
                                  AND (ISJSON(ValueText) = 0 OR LEFT(LTRIM(ValueText), 1) <> N'['))
        THROW 52715, N'A multi-choice answer must be a JSON array of the picked options.', 1;

    BEGIN TRAN;
    EXEC scope.usp_Intake_Ensure @ClientId = @ClientId, @IntakeId = @IntakeId OUTPUT;

    DELETE x FROM scope.Answer AS x
    JOIN #a AS a ON a.QuestionId = x.QuestionId
    WHERE x.TenantId = @TenantId AND x.IntakeId = @IntakeId AND a.ValueText IS NULL AND a.Notes IS NULL;

    UPDATE x SET ValueText = a.ValueText, Notes = a.Notes, ModifiedAt = @Now, ModifiedBy = @UserId
    FROM scope.Answer AS x
    JOIN #a AS a ON a.QuestionId = x.QuestionId
    WHERE x.TenantId = @TenantId AND x.IntakeId = @IntakeId AND (a.ValueText IS NOT NULL OR a.Notes IS NOT NULL)
      AND EXISTS (SELECT x.ValueText, x.Notes EXCEPT SELECT a.ValueText, a.Notes);

    INSERT INTO scope.Answer (TenantId, IntakeId, QuestionId, ValueText, Notes, ModifiedAt, ModifiedBy)
    SELECT @TenantId, @IntakeId, a.QuestionId, a.ValueText, a.Notes, @Now, @UserId
    FROM #a AS a
    WHERE (a.ValueText IS NOT NULL OR a.Notes IS NOT NULL)
      AND NOT EXISTS (SELECT 1 FROM scope.Answer AS x WHERE x.TenantId = @TenantId AND x.IntakeId = @IntakeId AND x.QuestionId = a.QuestionId);
    COMMIT;
END;
