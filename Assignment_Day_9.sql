CREATE DATABASE RetailOrderDB;

USE RetailOrderDB;

CREATE TABLE Customers (
    CustomerID INT PRIMARY KEY,
    CustomerName VARCHAR(100) NOT NULL
);

CREATE TABLE Products (
    ProductID INT PRIMARY KEY,
    ProductName VARCHAR(100) NOT NULL,
    SellingPrice DECIMAL(10,2) NOT NULL CHECK (SellingPrice >= 0),
    CostPrice DECIMAL(10,2) NOT NULL CHECK (CostPrice >= 0),
    SupplierName VARCHAR(100) NOT NULL,
    Stock INT NOT NULL CHECK (Stock >= 0),
    ReorderLevel INT NOT NULL DEFAULT 10
);

CREATE TABLE Orders (
    OrderID INT IDENTITY(1,1) PRIMARY KEY,
    CustomerID INT NOT NULL REFERENCES Customers(CustomerID),
    OrderDate DATE NOT NULL DEFAULT CAST(GETDATE() AS DATE),
    Status VARCHAR(20) NOT NULL DEFAULT 'Pending',
    FollowUpDate DATE NULL
);

CREATE TABLE OrderItems (
    OrderItemID INT IDENTITY(1,1) PRIMARY KEY,
    OrderID INT NOT NULL REFERENCES Orders(OrderID),
    ProductID INT NOT NULL REFERENCES Products(ProductID),
    Quantity INT NOT NULL CHECK (Quantity > 0),
    UnitPrice DECIMAL(10,2) NOT NULL CHECK (UnitPrice >= 0)
);


-- Inserting sample data into Customers, Products, Orders, and OrderItems tables

INSERT INTO Customers VALUES
(1, 'Arun'),
(2, 'Bala'),
(3, 'Charan');

INSERT INTO Products VALUES
(101, 'Laptop', 50000, 40000, 'Dell', 15, 5),
(102, 'Mouse', 500, 300, 'Logitech', 8, 10),
(103, 'Keyboard', 1200, 800, 'HP', 20, 10),
(104, 'Monitor', 12000, 9000, 'Samsung', 4, 5);

INSERT INTO Orders (CustomerID, OrderDate, Status)
VALUES
(1, DATEADD(DAY, -5, CAST(GETDATE() AS DATE)), 'Pending'),
(2, DATEADD(DAY, -2, CAST(GETDATE() AS DATE)), 'Pending'),
(3, DATEADD(DAY, -7, CAST(GETDATE() AS DATE)), 'Completed');

INSERT INTO OrderItems (OrderID, ProductID, Quantity, UnitPrice)
VALUES
(1, 101, 1, 50000),
(1, 102, 2, 500),
(2, 103, 1, 1200),
(3, 104, 1, 12000);

select * from Customers;
select * from Products;
select * from Orders;
select * from OrderItems;
--1.	Create vw_OrderSummary (hiding cost price and supplier columns) and vw_LowStock; demonstrate an updatable view with WITH CHECK OPTION.

--A)vw_OrderSummary 
create view vw_OrderSummary
as
select o.OrderID , c.CustomerName , o.OrderDate , o.Status , oi.ProductID ,
sum(oi.Quantity * oi.UnitPrice) as TotalAmount
from Orders o
join Customers c on o.CustomerID = c.CustomerID
join OrderItems oi on o.OrderID = oi.OrderID
GROUP BY o.OrderID , c.CustomerName , o. OrderDate, o.Status ,oi.ProductID

select * from vw_OrderSummary;

--B)vw_LowStock

create view vw_LowStock
as
select ProductID, ProductName, Stock, ReorderLevel
from Products   
where Stock<ReorderLevel
with CHECK OPTION;

select * from vw_LowStock;

--C. Demonstrate an updatable view

update vw_LowStock
set Stock = 9
where ProductID =102

update vw_LowStock
set Stock = 19
where ProductID =102


--	Create an indexed view for daily sales totals using SCHEMABINDING and note the restrictions you hit.

USE RetailOrderDB;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
GO

--Create the indexed view definition

CREATE VIEW dbo.vw_DailySales
WITH SCHEMABINDING
AS
SELECT
    o.OrderDate,
    COUNT_BIG(*) AS ItemRowCount,
    SUM(oi.Quantity * oi.UnitPrice) AS TotalSales
FROM dbo.Orders AS o
INNER JOIN dbo.OrderItems AS oi
    ON o.OrderID = oi.OrderID
GROUP BY o.OrderDate;
GO

--Create the unique clustered index

CREATE UNIQUE CLUSTERED INDEX IX_DailySales
ON dbo.vw_DailySales (OrderDate);
GO

SELECT *
FROM dbo.vw_DailySales WITH (NOEXPAND)
ORDER BY OrderDate;

INSERT INTO dbo.OrderItems
    (OrderID, ProductID, Quantity, UnitPrice)
VALUES
    (1, 103, 2, 1200);

SELECT *
FROM dbo.vw_DailySales WITH (NOEXPAND)
WHERE OrderDate = (
    SELECT OrderDate
    FROM dbo.Orders
    WHERE OrderID = 1
);

ALTER TABLE dbo.OrderItems
ALTER COLUMN UnitPrice DECIMAL(12,2) NOT NULL;

--3.	Write usp_PlaceOrder with input parameters and an OUTPUT parameter returning the order number; validate stock, 
--       insert the order and lines and update stock in one transaction with TRY...CATCH.

USE RetailOrderDB;
GO

CREATE OR ALTER PROCEDURE dbo.usp_PlaceOrder
    @CustomerID INT,
    @ProductID INT,
    @Quantity INT,
    @OrderNumber INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        SET @OrderNumber = NULL;

        -- Step 1: Validate quantity
        IF @Quantity <= 0
            THROW 50001, 'Quantity must be positive', 1;

        -- Step 2: Validate customer
        IF NOT EXISTS (
            SELECT 1
            FROM dbo.Customers
            WHERE CustomerID = @CustomerID
        )
            THROW 50002, 'Customer not found', 1;

        -- Step 3: Retrieve product price
        DECLARE @Price DECIMAL(10,2);

        SELECT @Price = SellingPrice
        FROM dbo.Products
        WHERE ProductID = @ProductID;

        IF @Price IS NULL
            THROW 50003, 'Product not found', 1;

        -- Step 4: Check and reduce stock
        UPDATE dbo.Products
        SET Stock = Stock - @Quantity
        WHERE ProductID = @ProductID
          AND Stock >= @Quantity;

        IF @@ROWCOUNT <> 1
            THROW 50004, 'Insufficient stock', 1;

        -- Step 5: Create order
        INSERT INTO dbo.Orders (CustomerID, Status)
        VALUES (@CustomerID, 'Pending');

        -- Step 6: Capture generated order number
        SET @OrderNumber = CONVERT(INT, SCOPE_IDENTITY());

        -- Step 7: Insert order item
        INSERT INTO dbo.OrderItems
            (OrderID, ProductID, Quantity, UnitPrice)
        VALUES
            (@OrderNumber, @ProductID, @Quantity, @Price);

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        SET @OrderNumber = NULL;

        THROW;
    END CATCH;
END;
GO

--execute the query

DECLARE @NewOrderID INT;

EXEC dbo.usp_PlaceOrder
    @CustomerID = 1,
    @ProductID = 103,
    @Quantity = 2,
    @OrderNumber = @NewOrderID OUTPUT;

SELECT @NewOrderID AS CreatedOrderNumber;

--Create a scalar function fn_OrderTotalWithTax and an inline table-valued function for a customer's orders; compare them with the procedure.

--2. Task 4A – Scalar Function: fn_OrderTotalWithTax

USE RetailOrderDB;
GO

CREATE OR ALTER FUNCTION dbo.fn_OrderTotalWithTax
(
    @OrderID INT
)
RETURNS DECIMAL(12,2)
AS
BEGIN
    DECLARE @Total DECIMAL(12,2);

    SELECT @Total =
        SUM(Quantity * UnitPrice) * 1.18
    FROM dbo.OrderItems
    WHERE OrderID = @OrderID;

    RETURN ISNULL(@Total, 0);
END;
GO

--3. Task 4B – Inline Table-Valued Function

CREATE OR ALTER FUNCTION dbo.fn_CustomerOrders
(
    @CustomerID INT
)
RETURNS TABLE
AS
RETURN
(
    SELECT
        o.OrderID,
        o.OrderDate,
        o.Status,
        SUM(oi.Quantity * oi.UnitPrice) AS TotalAmount
    FROM dbo.Orders AS o
    INNER JOIN dbo.OrderItems AS oi
        ON o.OrderID = oi.OrderID
    WHERE o.CustomerID = @CustomerID
    GROUP BY
        o.OrderID,
        o.OrderDate,
        o.Status
);
GO

--Write a cursor (FAST_FORWARD) that creates follow-up rows for orders pending for more than three days, then rewrite it as a set-based statement and compare.
USE RetailOrderDB;
GO

CREATE TABLE dbo.OrderFollowUps (
    FollowUpID INT IDENTITY(1,1) PRIMARY KEY,
    OrderID INT NOT NULL REFERENCES dbo.Orders(OrderID),
    FollowUpDate DATE NOT NULL DEFAULT CAST(GETDATE() AS DATE),
    Remarks VARCHAR(100) NOT NULL,
    CONSTRAINT UQ_OrderFollowUps UNIQUE (OrderID, FollowUpDate)
);

SELECT OrderID, OrderDate, Status
FROM dbo.Orders
WHERE Status = 'Pending'
  AND OrderDate < DATEADD(DAY, -3, CAST(GETDATE() AS DATE));

  DECLARE @OrderID INT;

DECLARE OrderCursor CURSOR LOCAL FAST_FORWARD FOR
SELECT o.OrderID
FROM dbo.Orders o
WHERE o.Status = 'Pending'
  AND o.OrderDate < DATEADD(DAY, -3, CAST(GETDATE() AS DATE))
  AND NOT EXISTS (
      SELECT 1
      FROM dbo.OrderFollowUps f
      WHERE f.OrderID = o.OrderID
        AND f.FollowUpDate = CAST(GETSELECT * FROM dbo.OrderFollowUps;DATE() AS DATE)
  );

OPEN OrderCursor;

FETCH NEXT FROM OrderCursor INTO @OrderID;

WHILE @@FETCH_STATUS = 0
BEGIN
    INSERT INTO dbo.OrderFollowUps (OrderID, Remarks)
    VUSE RetailOrderDB;
ALUES (@OrderID, 'Pending for more than 3 days');

    PRINT CONCAT('Follow-up created for Order ', @OrderID);

    FETCH NEXT FROM OrderCursor INTO @OrderID;
END;

CLOSE OrderCursor;
DEALLOCATE OrderCursor;

SELECT * FROM dbo.OrderFollowUps;


