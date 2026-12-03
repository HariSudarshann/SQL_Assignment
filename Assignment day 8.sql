--Day 8 Assignments

--Business Scenario

--A bank's core system transfers money between accounts; either both the debit and the credit succeed, or neither does.


CREATE DATABASE BankTransferDB;

USE BankTransferDB;


-- Create the Accounts table

CREATE TABLE Accounts (
    AccountID INT PRIMARY KEY,
    AccountHolder VARCHAR(100) NOT NULL,
    Balance DECIMAL(12,2) NOT NULL
        CHECK (Balance >= 0),
    Status VARCHAR(20) NOT NULL
        CHECK (Status IN ('Active', 'Inactive'))
);

--create the transfer table
CREATE TABLE Transfers (
    TransferID INT IDENTITY(1,1) PRIMARY KEY,
    FromAccountID INT NOT NULL,
    ToAccountID INT NOT NULL,
    Amount DECIMAL(12,2) NOT NULL
        CHECK (Amount > 0),
    TransferDate DATETIME2 NOT NULL
        DEFAULT SYSDATETIME(),

    FOREIGN KEY (FromAccountID)
        REFERENCES Accounts(AccountID),

    FOREIGN KEY (ToAccountID)
        REFERENCES Accounts(AccountID),

    CHECK (FromAccountID <> ToAccountID)
);

drop table if exists dbo.Transfers;
drop table if exists Transfers;

-- create the transactions table
CREATE TABLE Transactions (
    TransactionID INT IDENTITY(1,1) PRIMARY KEY,
    AccountID INT NOT NULL,
    TransferID INT NULL,
    TransactionType VARCHAR(10) NOT NULL
        CHECK (TransactionType IN
            ('DEBIT', 'CREDIT', 'FEE')),
    Amount DECIMAL(12,2) NOT NULL
        CHECK (Amount > 0),
    TransactionDate DATETIME2 NOT NULL
        DEFAULT SYSDATETIME(),

    FOREIGN KEY (AccountID)
        REFERENCES Accounts(AccountID),

    FOREIGN KEY (TransferID)
        REFERENCES Transfers(TransferID)
);

INSERT INTO dbo.Accounts
    (AccountID, AccountHolder, Balance, Status)
VALUES
    (101, 'Arun', 10000.00, 'Active'),
    (102, 'Bala', 5000.00, 'Active'),
    (103, 'Charan', 8000.00, 'Active'),
    (104, 'Deepak', 3000.00, 'Inactive');

select * from accounts;
select * from Transfers;
select * from Transactions;


--Task 1: Bank Funds Transfer

--Objective: Write a SQL Server transaction using BEGIN TRAN, COMMIT, ROLLBACK, TRY...CATCH, and THROW. 
--Validate the account balance and account status before transferring money.

USE BankTransferDB;

set XACT_ABORT ON;

DECLARE @FromAccountID INT = 101;
DECLARE @ToAccountID INT = 102;
DECLARE @TransferAmount DECIMAL(12,2) = 2000.00;    
DECLARE @TransferID INT;

BEGIN TRY
    BEGIN TRANSACTION;

    If @TransferAmount<=0
    throw 50000, 'Invalid transfer amount.', 1;

    if @fromAccountID = @toAccountID
    throw 50001, 'Cannot transfer to the same account.', 1;

    IF (
    SELECT COUNT(*)
    FROM Accounts WITH (UPDLOCK, HOLDLOCK)
    WHERE AccountID IN (@FromAccountID, @ToAccountID)
      AND Status = 'Active'
) <> 2
    THROW 50003, 'Account not found or inactive', 1;


    if(
        select balance from accounts where accountid = @fromaccountid
    ) < @TransferAmount
    throw 50002, 'Insufficient funds.', 1;


    -- Deduct the amount from the sender's account
    UPDATE Accounts
    SET Balance = Balance - @TransferAmount
    WHERE AccountID = @FromAccountID AND Status = 'Active'; 

    if @@ROWCOUNT = 0
    throw 50004, 'Failed to deduct amount from sender account.', 1;

    -- Add the amount to the receiver's account
    UPDATE Accounts
    SET Balance = Balance + @TransferAmount 
    WHERE AccountID = @ToAccountID AND Status = 'Active';

    if @@ROWCOUNT = 0
    throw 50005, 'Failed to add amount to receiver account.', 1;

    
    INSERT INTO dbo.Transfers (FromAccountID, ToAccountID, Amount)
    values (@FromAccountID, @ToAccountID, @TransferAmount);

    SET @TransferID = SCOPE_IDENTITY();

    -- Record the debit transaction for the sender
    INSERT INTO Transactions (AccountID, TransferID, TransactionType, Amount)
    VALUES (@FromAccountID, @TransferID, 'DEBIT', @TransferAmount);

    -- Record the credit transaction for the receiver
    INSERT INTO Transactions (AccountID, TransferID, TransactionType, Amount)
    VALUES (@ToAccountID, @TransferID, 'CREDIT', @TransferAmount);      

    COMMIT TRANSACTION;
    PRINT 'Transfer completed successfully.';       

END TRY
BEGIN CATCH
IF XACT_STATE() <> 0
        ROLLBACK TRANSACTION;
        
        SELECT
        ERROR_NUMBER() AS ErrorNumber,
        ERROR_MESSAGE() AS ErrorMessage,
        XACT_STATE() AS TransactionState;

END CATCH;


-- forces the transaction to roll back if an error occurs, ensuring that the database remains in a consistent state. The use of TRY...CATCH allows for graceful error handling and provides detailed information about any issues that arise during the transfer process.
USE BankTransferDB;
GO

DECLARE @FromAccount INT = 101;
DECLARE @ToAccount INT = 102;
DECLARE @Amount DECIMAL(12,2) = 20000.00; -- Intentionally set to a high value to trigger insufficient funds error

-- Check balances before transaction
SELECT * FROM Accounts
WHERE AccountID IN (101, 102);

BEGIN TRY
    BEGIN TRANSACTION;

    -- Step 1: Deduct money from sender
    UPDATE Accounts
    SET Balance = Balance - @Amount
    WHERE AccountID = @FromAccount AND Status = 'Active';

    -- Step 2: Force an error
    if (
        select balance from accounts where accountid = @fromaccount
    ) < 0
    THROW 50001, 'Insufficient funds for transfer', 1;

    -- Step 3: Credit receiver
    UPDATE Accounts
    SET Balance = Balance + @Amount
    WHERE AccountID = @ToAccount;

    COMMIT TRANSACTION;

END TRY

BEGIN CATCH

    -- Step 4: Check transaction state
    SELECT XACT_STATE() AS TransactionState,
    ERROR_MESSAGE() AS ErrorMessage;

    -- Step 5: Undo the debit
    IF XACT_STATE() <> 0
        ROLLBACK TRANSACTION;

    PRINT 'Transaction rolled back';

END CATCH;

-- Check balances after rollback
SELECT * FROM Accounts
WHERE AccountID IN (101, 102);


-- Use SAVE TRANSACTION to roll back only the fee posting and retain the transfer.

USE BankTransferDB;
GO

DECLARE @FromAccount INT = 101;
DECLARE @ToAccount INT = 102;
DECLARE @Amount DECIMAL(12,2) = 2000;
DECLARE @Fee DECIMAL(12,2) = 100;

BEGIN TRY
    BEGIN TRANSACTION;

    -- Step 1: Transfer money
    UPDATE Accounts
    SET Balance = Balance - @Amount
    WHERE AccountID = @FromAccount
      AND Status = 'Active'
      AND Balance >= @Amount;

    IF @@ROWCOUNT <> 1
        THROW 50001, 'Debit failed', 1;

    UPDATE Accounts
    SET Balance = Balance + @Amount
    WHERE AccountID = @ToAccount
      AND Status = 'Active';

    IF @@ROWCOUNT <> 1
        THROW 50002, 'Credit failed', 1;

    -- Step 2: Create savepoint
    SAVE TRANSACTION AfterTransfer;

    -- Step 3: Deduct bank fee
    UPDATE Accounts
    SET Balance = Balance - @Fee
    WHERE AccountID = @FromAccount
      AND Balance >= @Fee;

    -- Step 4: Simulate fee posting failure
    -- Undo only the fee
    ROLLBACK TRANSACTION AfterTransfer;

    -- Step 5: Keep the money transfer
    COMMIT TRANSACTION;

    PRINT 'Transfer successful, fee cancelled';

END TRY
BEGIN CATCH

    IF XACT_STATE() <> 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_MESSAGE() AS ErrorMessage;

END CATCH;

-- Check final balances
SELECT *
FROM Accounts
WHERE AccountID IN (101, 102);


--4.	Demonstrate a deadlock using two sessions that update two accounts in opposite order; read the deadlock graph and fix it with a consistent lock order.

-- Session 1 – Transaction A

USE BankTransferDB;
GO

BEGIN TRANSACTION;

-- Lock Account 101
UPDATE Accounts
SET Balance = Balance + 100
WHERE AccountID = 101;

-- Wait for Session 2
WAITFOR DELAY '00:00:10';

-- Try to update Account 102
UPDATE Accounts
SET Balance = Balance - 100
WHERE AccountID = 102;

COMMIT TRANSACTION;


-- deadlock graph 
;WITH DeadlockEvents AS
(
    SELECT CAST(event_data AS XML) AS EventData
    FROM sys.fn_xe_file_target_read_file(
        'system_health*.xel', NULL, NULL, NULL
    )
    WHERE object_name = 'xml_deadlock_report'
)
SELECT TOP (5)
    EventData.query(
        '/event/data/value/deadlock'
    ) AS DeadlockGraph
FROM DeadlockEvents
ORDER BY EventData.value(
    '(/event/@timestamp)[1]',
    'datetime2'
) DESC;

--Fixed sessions
USE BankTransferDB;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT 'Session 1: Updating Account 101';

    UPDATE Accounts
    SET Balance = Balance + 100
    WHERE AccountID = 101;

    PRINT 'Session 1: Waiting for 10 seconds';

    WAITFOR DELAY '00:00:10';

    PRINT 'Session 1: Updating Account 102';

    UPDATE Accounts
    SET Balance = Balance - 100
    WHERE AccountID = 102;

    COMMIT TRANSACTION;

    PRINT 'Session 1: COMMIT successful';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    THROW;
END CATCH;


-- Create a covering index for the 'account statement by date' query using INCLUDE columns and compare the logical reads before and after.

-- Execute the query before creating the index

USE BankTransferDB;
GO

SET STATISTICS IO ON;

SELECT
    TransactionID,
    AccountID,
    TransactionDate,
    TransactionType,
    Amount,
    TransferID
FROM Transactions
WHERE AccountID = 101
  AND TransactionDate >= '2026-01-01'
  AND TransactionDate < '2027-01-01'
ORDER BY TransactionDate;

SET STATISTICS IO OFF;

-- creating non-clustered Index

CREATE NONCLUSTERED INDEX IX_Transactions_Statement
ON Transactions (AccountID, TransactionDate)
INCLUDE (TransactionType, Amount, TransferID);

--Execute the query after creating the index

SET STATISTICS IO ON;

SELECT
    TransactionID,
    AccountID,
    TransactionDate,
    TransactionType,
    Amount,
    TransferID
FROM Transactions
WHERE AccountID = 101
  AND TransactionDate >= '2026-01-01'
  AND TransactionDate < '2027-01-01'
ORDER BY TransactionDate;

SET STATISTICS IO OFF;


--Verify that the index was created

SELECT
    name AS IndexName,
    type_desc AS IndexType
FROM sys.indexes
WHERE object_id = OBJECT_ID('Transactions');
