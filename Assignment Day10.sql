
--Day 10 

--Business Scenario
---A retailer must keep a tamper-evident history of every price change and block prices below cost.

---	Create an AFTER UPDATE trigger on ProductPrice 
     --that writes old price, new price, user and time into PriceAudit using the inserted and deleted tables (set-based and multi-row safe).

USE RetailOrderDB;

UPDATE Products
set SellingPrice = 49000
where ProductID IN(101,103)

create table productaudit(
    audit_id INT IDENTITY(1,1) PRIMARY KEY,
    ProductID INT NOT NULL,
    old_value DECIMAL(10,2) ,
    new_value DECIMAL(10,2),
    changed_at DATETIME NOT NULL
    DEFAULT SYSDATETIME()
)


UPDATE Products
set SellingPrice = 75000
where ProductID = 101

GO

create or alter TRIGGER trg_productsview 
on Products 
AFTER  UPDATE 
as 
BEGIN
    set NOCOUNT ON;
    if UPDATE(SellingPrice)
    BEGIN
        insert into productaudit (ProductID,old_value,new_value,changed_at)
        select 
           i.ProductID , d.SellingPrice,i.SellingPrice , SYSDATETIME()
           from inserted i join deleted d on i.ProductID = d.ProductID  where i.SellingPrice<>d.SellingPrice
    END
END

GO

select * FROM productaudit


--Task 2. Create an INSTEAD OF UPDATE trigger that rejects any price below cost and logs the rejected attempt.

CREATE TABLE dbo.RejectedPriceAudit (
    RejectID INT IDENTITY(1,1) PRIMARY KEY,
    ProductID INT NOT NULL,
    OldPrice DECIMAL(10,2),
    AttemptedPrice DECIMAL(10,2),
    CostPrice DECIMAL(10,2),
    AttemptedBy SYSNAME NOT NULL,
    AttemptedAt DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
    Reason VARCHAR(100)
);

GO

DROP TRIGGER IF EXISTS dbo.trg_productsview;

GO


-- create an view 
create or alter view priceview
as 
select 
   ProductID ,
   ProductName ,
   SellingPrice,
   CostPrice
   from Products

GO

CREATE OR ALTER TRIGGER dbo.trg_ValidateProductPrice
ON priceview
INSTEAD OF UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Reject any price below cost
    IF EXISTS (
        SELECT 1
        FROM inserted
        WHERE SellingPrice < CostPrice
    )
    BEGIN
        INSERT INTO dbo.RejectedPriceAudit
            (ProductID, OldPrice, AttemptedPrice,
             CostPrice, AttemptedBy, Reason)
        SELECT
            i.ProductID,
            d.SellingPrice,
            i.SellingPrice,
            i.CostPrice,
            ORIGINAL_LOGIN(),
            'Selling price below cost'
        FROM inserted i
        INNER JOIN deleted d
            ON i.ProductID = d.ProductID
        WHERE i.SellingPrice < i.CostPrice;

        RAISERROR(
            'Price cannot be lower than cost price',
            10, 1
        );

        RETURN;
    END;

    -- Apply valid price updates
    UPDATE p
    SET p.SellingPrice = i.SellingPrice
    FROM dbo.Products p
    INNER JOIN inserted i
        ON p.ProductID = i.ProductID;
END;

    GO
GO

SELECT ProductID, ProductName, CostPrice, SellingPrice
FROM dbo.Products
WHERE ProductID = 101;

update priceview set SellingPrice = 34000 where ProductID = 101

UPDATE priceview
SET SellingPrice =
    CASE
        WHEN ProductID = 102 THEN 70000
        WHEN ProductID = 103 THEN 15000
    END
WHERE ProductID IN (102, 103);

SELECT * FROM RejectedPriceAudit

--3.Test with single-row and multi-row updates and submit the evidence.


USE RetailOrderDB;
GO

-- Test 1: Single-row valid update
UPDATE priceview
SET SellingPrice = 56000
WHERE ProductID = 101;

SELECT * FROM dbo.Products WHERE ProductID = 101;
SELECT * FROM productaudit ORDER BY audit_ID DESC;
GO

-- Test 2: Single-row invalid update
UPDATE priceview
SET SellingPrice = 35000
WHERE ProductID = 101;

SELECT * FROM dbo.Products WHERE ProductID = 101;
SELECT * FROM dbo.RejectedPriceAudit ORDER BY RejectID DESC;
GO

-- Test 3: Multi-row valid update
UPDATE priceview
SET SellingPrice =
    CASE
        WHEN ProductID = 102 THEN 600
        WHEN ProductID = 103 THEN 1500
    END
WHERE ProductID IN (102, 103);

SELECT * FROM dbo.Products WHERE ProductID IN (102, 103);
SELECT * FROM productaudit ORDER BY audit_id DESC;
GO

-- Test 4: Multi-row invalid update
UPDATE priceview
SET SellingPrice =
    CASE
        WHEN ProductID = 102 THEN 200
        WHEN ProductID = 103 THEN 1700
    END
WHERE ProductID IN (102, 103);

SELECT * FROM dbo.Products WHERE ProductID IN (102, 103);
SELECT * FROM dbo.RejectedPriceAudit ORDER BY RejectID DESC;
GO

-- 4.List two risks of triggers (hidden logic, cascading effects) and a case where application code is better.
--Risk 1 – Hidden Logic

UPDATE dbo.Products
SET SellingPrice = 58000
WHERE ProductID = 101;

USE RetailOrderDB;
GO

SELECT
    t.name AS TriggerName,
    OBJECT_NAME(t.parent_id) AS TableOrViewName,
    t.is_disabled AS IsDisabled
FROM sys.triggers t
WHERE t.parent_id IN (
    OBJECT_ID('dbo.Products'),
    OBJECT_ID('dbo.vw_ProductPrice')
);

SELECT
    OBJECT_NAME(object_id) AS TriggerName,
    definition AS TriggerCode
FROM sys.sql_modules
WHERE object_id IN (
    OBJECT_ID('dbo.trg_ProductPriceAudit'),
    OBJECT_ID('dbo.trg_ValidateProductPrice')
);

--Risk 2 – Cascading Effects

EXEC sp_configure 'nested triggers';

SELECT
    name,
    is_disabled
FROM sys.triggers
WHERE parent_id IN (
    OBJECT_ID('dbo.Products'),
    OBJECT_ID('dbo.vw_ProductPrice')
);

-- 5. Write a report procedure that accepts the sort column and direction using sp_executesql with QUOTENAME and parameters

USE RetailOrderDB;
GO

CREATE OR ALTER PROCEDURE dbo.usp_ProductPriceReport
    @SortColumn NVARCHAR(128) = 'ProductID',
    @SortDirection NVARCHAR(100) = 'ASC',
    @MinPrice DECIMAL(10,2) = 0
AS
BEGIN
    SET NOCOUNT ON;

    -- Validate sort column
    IF @SortColumn IS NULL OR @SortColumn NOT IN
        ('ProductID', 'ProductName', 'SellingPrice', 'CostPrice')
    BEGIN
        RAISERROR('Invalid sort column', 16, 1);
        RETURN;
    END;

    -- Validate sort direction
    IF @SortDirection IS NULL OR @SortDirection NOT IN ('ASC', 'DESC')
    BEGIN
        RAISERROR('Invalid sort direction', 16, 1);
        RETURN;
    END;

    DECLARE @SQL NVARCHAR(MAX);

    -- Build dynamic SQL securely
    SET @SQL = N'
        SELECT ProductID, ProductName, CostPrice, SellingPrice
        FROM dbo.Products
        WHERE SellingPrice >= @Price
        ORDER BY ' + QUOTENAME(@SortColumn) + N' ' + @SortDirection;

    -- Execute using parameterized query
    EXEC sp_executesql
        @SQL,
        N'@Price DECIMAL(10,2)',
        @Price = @MinPrice;
END;
GO

-- test 1 : Valid ascending order
EXEC dbo.usp_ProductPriceReport
    @SortColumn = 'SellingPrice',
    @SortDirection = 'ASC',
    @MinPrice = 0;

-- test 2: Valid descending order
EXEC dbo.usp_ProductPriceReport
    @SortColumn = 'SellingPrice',
    @SortDirection = 'DESC',
    @MinPrice = 1000;

-- Test 3 : SQL injection attempt through sort column
EXEC dbo.usp_ProductPriceReport
    @SortColumn = 'SellingPrice; SELECT 999; --',
    @SortDirection = 'ASC',
    @MinPrice = 0;

