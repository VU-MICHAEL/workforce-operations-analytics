-- Temporary test records only. Roll back on success and failure.
SET XACT_ABORT OFF;
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT ops.Queue VALUES(-999,'TEST_ONLY','Test queue');
    INSERT ops.Ticket VALUES(-999,-999,'20260101','20260101');
    BEGIN TRY
        INSERT ops.Ticket VALUES(-998,-999,'20260102','20260101');
        THROW 51003,'Response before intake was accepted',1;
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER()<>547 THROW;
    END CATCH;
    BEGIN TRY
        INSERT ops.Ticket VALUES(-997,-998,'20260102',NULL);
        THROW 51004,'Orphan ticket was accepted',1;
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER()<>547 THROW;
    END CATCH;
    IF NOT EXISTS(SELECT 1 FROM ops.Block WHERE StartLocal='08:00') INSERT ops.Block VALUES(-999,'08:00','12:00');
    BEGIN TRY
        INSERT ops.Requirement SELECT '20260101',-999,BlockID,-1 FROM ops.Block WHERE StartLocal='08:00';
        THROW 51005,'Negative capacity was accepted',1;
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER()<>547 THROW;
    END CATCH;
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT>0 ROLLBACK;
    THROW;
END CATCH;
SELECT 'Constraint tests passed. Test rows rolled back.';

