USE master;
GO

IF DB_ID(N'RetailInventoryDB') IS NOT NULL
BEGIN
    ALTER DATABASE RetailInventoryDB SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE RetailInventoryDB;
END
GO

--Set 1 – Retail Inventory Management

--Business Scenario:

--A retailer keeps stock in a single spreadsheet (SKU, product name, category, supplier name, supplier phone, warehouse, quantity, reorder level).

--Tasks :

--   1. Normalise the spreadsheet to 3NF, list the insert, update and delete anomalies in the original and draw the ER diagram.
--   2. Write the T-SQL script that creates the database and tables with IDENTITY keys, primary keys, foreign keys, UNIQUE, CHECK (quantity >= 0), DEFAULT and referential actions.
--   3. Use a SEQUENCE object to generate purchase-order numbers and explain when IDENTITY or SEQUENCE is the better choice.
--   4. Insert at least 10 rows per table and demonstrate four deliberately failing inserts (duplicate key, missing parent, negative quantity, NULL in a mandatory column).
--   5. Use MERGE with an OUTPUT clause to synchronise a supplier-feed table into the stock table and capture the inserted and updated rows.


-- schema.sql 
CREATE DATABASE RetailInventoryDB;
GO

USE RetailInventoryDB;
GO

CREATE TABLE dbo.Categories
(
    CategoryID INT IDENTITY(1,1) PRIMARY KEY,
    CategoryName VARCHAR(50) NOT NULL UNIQUE
);
GO

CREATE TABLE dbo.Suppliers (
    SupplierID INT IDENTITY PRIMARY KEY,
    SupplierName NVARCHAR(100) NOT NULL UNIQUE,
    SupplierPhone NVARCHAR(15) NOT NULL
);
GO

CREATE TABLE dbo.Warehouses (
    WarehouseID INT IDENTITY PRIMARY KEY,
    WarehouseName NVARCHAR(100) NOT NULL UNIQUE, 
    City NVARCHAR(100) NOT NULL
);
GO

CREATE TABLE dbo.Products (
    ProductID INT IDENTITY(1,1) PRIMARY KEY, 
    SKU VARCHAR(20) NOT NULL UNIQUE, 
    ProductName NVARCHAR(150) NOT NULL, 
    CategoryID INT NOT NULL, 
    SupplierID INT NOT NULL,
    ReorderLevel INT NOT NULL CONSTRAINT DF_Products_Reorder DEFAULT (10), 
    CONSTRAINT CK_Products_Reorder CHECK (ReorderLevel >= 0), 
    CONSTRAINT FK_Products_Categories FOREIGN KEY(CategoryID) REFERENCES dbo.Categories(CategoryID) ON DELETE NO ACTION, 
    CONSTRAINT FK_Products_Suppliers FOREIGN KEY(SupplierID) REFERENCES dbo.Suppliers(SupplierID) ON DELETE NO ACTION
);
GO

CREATE TABLE dbo.Stock (
    StockID INT IDENTITY(1,1) PRIMARY KEY, 
    ProductID INT NOT NULL, 
    WarehouseID INT NOT NULL, 
    Quantity INT NOT NULL CONSTRAINT DF_Stock_Quantity DEFAULT (0), LastUpdated DATETIME2(0) NOT NULL CONSTRAINT DF_Stock_Updated DEFAULT (SYSDATETIME()), 
    CONSTRAINT UQ_Stock_ProductWarehouse UNIQUE(ProductID,WarehouseID), CONSTRAINT CK_Stock_Quantity CHECK(Quantity >= 0), 
    CONSTRAINT FK_Stock_Products FOREIGN KEY(ProductID) REFERENCES dbo.Products(ProductID) ON DELETE CASCADE, 
    CONSTRAINT FK_Stock_Warehouses FOREIGN KEY(WarehouseID) REFERENCES dbo.Warehouses(WarehouseID) ON DELETE NO ACTION
);
GO

-- 3.	Use a SEQUENCE object to generate purchase-order numbers and explain when IDENTITY or SEQUENCE is the better choice.

CREATE SEQUENCE dbo.PurchaseOrderSeq AS BIGINT START WITH 10001 INCREMENT BY 1 NO CYCLE;


--Purchase order table
CREATE TABLE dbo.PurchaseOrders (PurchaseOrderID INT IDENTITY(1,1) PRIMARY KEY,
 PONumber BIGINT NOT NULL CONSTRAINT DF_PO_Number DEFAULT (NEXT VALUE FOR dbo.PurchaseOrderSeq), 
 SupplierID INT NOT NULL, 
 OrderDate DATE NOT NULL CONSTRAINT DF_PO_Date DEFAULT (CONVERT(DATE,GETDATE())), Status VARCHAR(20) NOT NULL CONSTRAINT DF_PO_Status DEFAULT ('Pending'), 
 CONSTRAINT UQ_PO_Number UNIQUE(PONumber), CONSTRAINT CK_PO_Status CHECK(Status IN ('Pending','Approved','Received','Cancelled')),
 CONSTRAINT FK_PO_Supplier FOREIGN KEY(SupplierID) REFERENCES dbo.Suppliers(SupplierID) ON DELETE NO ACTION);
GO

 CREATE TABLE dbo.SupplierFeed (
    FeedID INT IDENTITY(1,1) PRIMARY KEY, 
 ProductID INT NOT NULL, 
 WarehouseID INT NOT NULL, 
 Quantity INT NOT NULL, 
 ReceivedAt DATETIME2(0) NOT NULL CONSTRAINT DF_Feed_Received DEFAULT (SYSDATETIME()), CONSTRAINT UQ_Feed_ProductWarehouse UNIQUE(ProductID,WarehouseID), 
 CONSTRAINT CK_Feed_Quantity CHECK(Quantity >= 0), 
 CONSTRAINT FK_Feed_Product FOREIGN KEY(ProductID) REFERENCES dbo.Products(ProductID), 
 CONSTRAINT FK_Feed_Warehouse FOREIGN KEY(WarehouseID) REFERENCES dbo.Warehouses(WarehouseID));
GO

 --- insert sample data into Categories, Suppliers, Warehouses, Products, and Stock tables
 INSERT INTO dbo.Categories(CategoryName) 
 VALUES (N'Electronics'),(N'Furniture'),(N'Groceries'),(N'Clothing'),(N'Stationery'),(N'Appliances'),(N'Sports'),(N'Beauty'),(N'Toys'),(N'Automotive');

 INSERT INTO dbo.Suppliers(SupplierName,SupplierPhone) VALUES (N'TechWorld','9876543210'),(N'FurniMart','9123456780'),(N'FreshFarm','9000000003'),(N'StyleHub','9000000004'),(N'PaperPoint','9000000005'),(N'HomeTech','9000000006'),(N'FitZone','9000000007'),(N'GlowCare','9000000008'),(N'PlayBox','9000000009'),(N'AutoPlus','9000000010');
INSERT INTO dbo.Warehouses(WarehouseName,City) VALUES (N'Central Chennai',N'Chennai'),(N'Madurai Depot',N'Madurai'),(N'Coimbatore Hub',N'Coimbatore'),(N'Trichy Storage',N'Tiruchirappalli'),(N'Salem Depot',N'Salem'),(N'Tirunelveli Hub',N'Tirunelveli'),(N'Vellore Store',N'Vellore'),(N'Erode Depot',N'Erode'),(N'Thanjavur Hub',N'Thanjavur'),(N'Tuticorin Store',N'Thoothukudi');
INSERT INTO dbo.Products(SKU,ProductName,CategoryID,SupplierID,ReorderLevel) VALUES ('P001',N'Laptop',1,1,10),('P002',N'Office Chair',2,2,10),('P003',N'Rice Bag',3,3,20),('P004',N'T-Shirt',4,4,15),('P005',N'Notebook',5,5,30),('P006',N'Mixer Grinder',6,6,8),('P007',N'Football',7,7,12),('P008',N'Shampoo',8,8,25),('P009',N'Puzzle Set',9,9,10),('P010',N'Car Polish',10,10,10);
INSERT INTO dbo.Stock(ProductID,WarehouseID,Quantity) VALUES (1,1,25),(2,2,40),(3,3,100),(4,4,60),(5,5,200),(6,6,15),(7,7,35),(8,8,80),(9,9,20),(10,10,45);
INSERT INTO dbo.PurchaseOrders(SupplierID,Status) VALUES (1,'Pending'),(2,'Approved'),(3,'Received'),(4,'Pending'),(5,'Approved'),(6,'Received'),(7,'Pending'),(8,'Approved'),(9,'Received'),(10,'Pending');
INSERT INTO dbo.SupplierFeed(ProductID,WarehouseID,Quantity) VALUES (1,1,30),(2,2,35),(3,3,110),(4,4,70),(5,5,190),(6,6,20),(7,7,40),(8,8,75),(9,9,25),(10,10,50);
GO

SELECT * FROM dbo.Categories;
SELECT * FROM dbo.Suppliers;
SELECT * FROM dbo.Warehouses;
SELECT * FROM dbo.Products;
SELECT * FROM dbo.Stock;
SELECT * FROM dbo.PurchaseOrders;
SELECT * FROM dbo.SupplierFeed;
GO

-- Execute each statement separately; each is intentionally invalid.
-- 1. Duplicate SKU (UNIQUE violation)
INSERT INTO dbo.Products(SKU,ProductName,CategoryID,SupplierID) VALUES ('P001',N'Duplicate Laptop',1,1);


-- 2. Missing parent SupplierID (FOREIGN KEY violation)
INSERT INTO dbo.Products(SKU,ProductName,CategoryID,SupplierID) VALUES ('P999',N'Orphan Product',1,9999);

-- 3. Negative stock (CHECK violation)
INSERT INTO dbo.Stock(ProductID,WarehouseID,Quantity) VALUES (1,3,-5);


-- 4. NULL in mandatory ProductName (NOT NULL violation)
INSERT INTO dbo.Products(SKU,ProductName,CategoryID,SupplierID) VALUES ('P998',NULL,1,1);
GO


--5. Use MERGE with an OUTPUT clause to synchronise a supplier-feed table into the stock table and capture the inserted and updated rows.
-- Review the differences before synchronization.

USE RetailInventoryDB;
GO

-- Step 1: Add new supplier data
INSERT INTO dbo.SupplierFeed
    (ProductID, WarehouseID, Quantity)
VALUES (1, 6, 12);

-- Step 2: Create a table to store changes
DECLARE @Audit TABLE
(
    ActionType VARCHAR(10),
    ProductID INT,
    WarehouseID INT,
    OldQty INT,
    NewQty INT
);

-- Step 3: Synchronize stock
MERGE dbo.Stock AS T
USING dbo.SupplierFeed AS S
ON T.ProductID = S.ProductID
AND T.WarehouseID = S.WarehouseID

WHEN MATCHED AND T.Quantity <> S.Quantity
THEN
    UPDATE SET
        T.Quantity = S.Quantity,
        T.LastUpdated = SYSDATETIME()

WHEN NOT MATCHED BY TARGET
THEN
    INSERT (ProductID, WarehouseID, Quantity)
    VALUES (S.ProductID, S.WarehouseID, S.Quantity)

OUTPUT
    $action,
    inserted.ProductID,
    inserted.WarehouseID,
    deleted.Quantity,
    inserted.Quantity
INTO @Audit;

-- Step 4: Display changes
SELECT * FROM @Audit;

-- Step 5: Display final stock
SELECT * FROM dbo.Stock;


