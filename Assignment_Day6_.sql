create database retailsales;

use retailsales;
CREATE TABLE dbo.Categories (CategoryID int IDENTITY(1,1) PRIMARY KEY, CategoryName nvarchar(60) NOT NULL UNIQUE);

CREATE TABLE dbo.Customers (
    CustomerID int IDENTITY(1,1) PRIMARY KEY,
    FirstName nvarchar(60) NOT NULL,
    LastName nvarchar(60) NOT NULL,
    City nvarchar(60) NOT NULL,
    Email nvarchar(120) NULL,
    Phone varchar(20) NULL,
    JoinDate date NOT NULL DEFAULT CAST(GETDATE() AS date)
);

CREATE TABLE dbo.Products (
    ProductID int IDENTITY(1,1) PRIMARY KEY, 
    ProductName nvarchar(100) NOT NULL, 
    CategoryID int NOT NULL REFERENCES dbo.Categories(CategoryID), 
    ListPrice decimal(12,2) NOT NULL CHECK(ListPrice>=0)
    );

CREATE TABLE dbo.Orders (
    OrderID int IDENTITY(1,1) PRIMARY KEY, 
    CustomerID int NOT NULL REFERENCES dbo.Customers(CustomerID),
     OrderDate date NOT NULL, 
     OrderStatus varchar(20) NOT NULL DEFAULT 'Placed'
     );

CREATE TABLE dbo.OrderItems (
    OrderItemID int IDENTITY(1,1) PRIMARY KEY, 
    OrderID int NOT NULL REFERENCES dbo.Orders(OrderID), 
    ProductID int NOT NULL REFERENCES dbo.Products(ProductID), 
    Quantity int NOT NULL CHECK(Quantity>0), 
    UnitPrice decimal(12,2) NOT NULL CHECK(UnitPrice>=0), UNIQUE(OrderID, ProductID)
);

CREATE TABLE dbo.Payments (
    PaymentID int IDENTITY(1,1) PRIMARY KEY, 
    OrderID int NOT NULL REFERENCES dbo.Orders(OrderID), 
    PaymentDate date NOT NULL, Amount decimal(12,2) NULL CHECK(Amount>=0), 
    PaymentMethod varchar(30) NOT NULL
    
    );

    INSERT INTO dbo.Categories(CategoryName) VALUES ('Electronics'),('Furniture'),('Groceries');

INSERT INTO dbo.Customers(FirstName,LastName,City,Email,Phone,JoinDate) VALUES
('Arun','Kumar','Chennai','arun@example.com','9876543210','2026-01-01'),
('Meena','Ravi','Madurai','meena@example.com','9876543211','2026-01-02'),
('Priya','S','Chennai','priya.example.com','9876543212','2026-01-03'),
('Karthik','R','Coimbatore','karthik@example.com','12345','2026-01-04'),
('Divya','M','Trichy','divya@example.com','9876543214','2026-01-05'),
('Sanjay','N','Salem','sanjay@example.com','9876543215','2026-01-06'),
('Nila','P','Chennai','nila@example.com','9876543216','2026-01-07'),
('Vijay','T','Madurai','vijay@example.com','9876543217','2026-01-08');
INSERT INTO dbo.Products(ProductName,CategoryID,ListPrice) VALUES
('Laptop',1,50000),('Mouse',1,500),('Keyboard',1,1000),('Chair',2,3000),('Desk',2,7000),('Rice Bag',3,1500);
INSERT INTO dbo.Orders(CustomerID,OrderDate) VALUES
(1,'2026-01-05'),(1,'2026-01-12'),(1,'2026-02-02'),(1,'2026-02-20'),
(2,'2026-01-15'),(2,'2026-02-10'),(3,'2026-01-18'),(4,'2026-02-12'),
(5,'2026-03-01'),(6,'2026-03-05'),(7,'2026-03-10'),(1,'2026-03-15');
INSERT INTO dbo.OrderItems(OrderID,ProductID,Quantity,UnitPrice) VALUES
(1,1,1,50000),(2,2,2,500),(3,4,1,3000),(4,3,1,1000),
(5,5,1,7000),(6,6,2,1500),(7,2,1,500),(8,4,2,3000),
(9,1,1,50000),(10,6,1,1500),(11,3,2,1000),(12,2,3,500);
INSERT INTO dbo.Payments(OrderID,PaymentDate,Amount,PaymentMethod) VALUES
(1,'2026-01-05',50000,'Card'),(2,'2026-01-12',1000,'UPI'),
(3,'2026-02-02',3000,'UPI'),(4,'2026-02-20',1000,'Card'),
(5,'2026-01-15',7000,'Cash'),(6,'2026-02-10',3000,'UPI'),
(7,'2026-01-18',500,'Card'),(8,'2026-02-12',6000,'UPI'),
(9,'2026-03-01',50000,'Card'),(10,'2026-03-05',1500,'Cash'),
(11,'2026-03-10',NULL,'Pending');


/* Q1.1 Top five products by gross sales revenue */
SELECT TOP (5) p.ProductID,p.ProductName,SUM(oi.Quantity*oi.UnitPrice) AS Revenue
FROM dbo.OrderItems oi JOIN dbo.Products p ON p.ProductID=oi.ProductID
GROUP BY p.ProductID,p.ProductName ORDER BY Revenue DESC;

/* Q1.2 Month-wise gross sales */
SELECT CONVERT(char(7),o.OrderDate,120) AS SalesMonth,SUM(oi.Quantity*oi.UnitPrice) AS Revenue
FROM dbo.Orders o JOIN dbo.OrderItems oi ON oi.OrderID=o.OrderID
GROUP BY CONVERT(char(7),o.OrderDate,120) ORDER BY SalesMonth;

/* Q1.3 Customers with more than 3 orders */
SELECT c.CustomerID,CONCAT(c.FirstName,' ',c.LastName) AS CustomerName,COUNT(o.OrderID) AS OrderCount
FROM dbo.Customers c JOIN dbo.Orders o ON o.CustomerID=c.CustomerID
GROUP BY c.CustomerID,c.FirstName,c.LastName HAVING COUNT(o.OrderID)>3 ORDER BY OrderCount DESC;
/* Q1.4 Average basket value by city (one basket = one order) */
WITH OrderTotals AS (
 SELECT o.OrderID,c.City,SUM(oi.Quantity*oi.UnitPrice) AS BasketTotal
 FROM dbo.Orders o JOIN dbo.Customers c ON c.CustomerID=o.CustomerID
 JOIN dbo.OrderItems oi ON oi.OrderID=o.OrderID GROUP BY o.OrderID,c.City
)
SELECT City,COUNT(*) AS OrderCount,CAST(AVG(BasketTotal) AS decimal(12,2)) AS AvgBasketValue
FROM OrderTotals GROUP BY City ORDER BY City;
/* Q1.5 Orders without any payment record (not merely NULL amount) */
SELECT o.OrderID,o.OrderDate,c.FirstName,c.LastName
FROM dbo.Orders o JOIN dbo.Customers c ON c.CustomerID=o.CustomerID
LEFT JOIN dbo.Payments pay ON pay.OrderID=o.OrderID
WHERE pay.PaymentID IS NULL ORDER BY o.OrderID;
/* Q1.6 Customers with no orders */
SELECT c.CustomerID,CONCAT(c.FirstName,' ',c.LastName) AS CustomerName
FROM dbo.Customers c LEFT JOIN dbo.Orders o ON o.CustomerID=c.CustomerID
WHERE o.OrderID IS NULL ORDER BY c.CustomerID;
/* Q1.7 Category revenue share (gross sales) */
WITH CategorySales AS (
 SELECT cat.CategoryName,SUM(oi.Quantity*oi.UnitPrice) AS Revenue
 FROM dbo.Categories cat JOIN dbo.Products p ON p.CategoryID=cat.CategoryID
 JOIN dbo.OrderItems oi ON oi.ProductID=p.ProductID
 GROUP BY cat.CategoryName
)
SELECT CategoryName,Revenue,
 ROUND(100.0*Revenue/NULLIF(SUM(Revenue) OVER(),0),2) AS RevenueSharePct
FROM CategorySales ORDER BY Revenue DESC;
/* Q1.8 Day with highest gross sales (ties included) */


WITH DailySales AS (
 SELECT o.OrderDate,SUM(oi.Quantity*oi.UnitPrice) AS Revenue
 FROM dbo.Orders o JOIN dbo.OrderItems oi ON oi.OrderID=o.OrderID
 GROUP BY o.OrderDate
)
SELECT TOP (1) WITH TIES OrderDate,Revenue FROM DailySales ORDER BY Revenue DESC;


/* Q2 String, date, math functions */
SELECT c.CustomerID,UPPER(CONCAT(c.FirstName,' ',c.LastName)) AS DisplayName,
 CONCAT(UPPER(c.City),' - ',COALESCE(c.Email,'EMAIL NOT PROVIDED')) AS ContactLabel,
 DATEDIFF(DAY,c.JoinDate,CAST('2026-03-31' AS date)) AS DaysSinceJoining,
 FORMAT(c.JoinDate,'dd MMM yyyy','en-US') AS FriendlyJoinDate
FROM dbo.Customers c ORDER BY c.CustomerID;


SELECT o.OrderID,FORMAT(o.OrderDate,'dd MMM yyyy','en-US') AS FriendlyOrderDate,
 ROUND(SUM(oi.Quantity*oi.UnitPrice),2) AS RoundedOrderTotal
FROM dbo.Orders o JOIN dbo.OrderItems oi ON oi.OrderID=o.OrderID
GROUP BY o.OrderID,o.OrderDate ORDER BY o.OrderID;


/* Q3 Identify invalid contacts using SQL Server 2025 regex functions */
SELECT CustomerID, Email, Phone
FROM dbo.Customers
WHERE NOT REGEXP_LIKE(Email, '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$')
   OR NOT REGEXP_LIKE(Phone, '^[6-9][0-9]{9}$')
   OR Email IS NULL
   OR Phone IS NULL;

   
/* Non-destructive cleaning preview: remove non-digits; remove spaces around email */
SELECT CustomerID,Email,REGEXP_REPLACE(COALESCE(Email,''),'\s+','') AS CleanedEmail,
 Phone,REGEXP_REPLACE(COALESCE(Phone,''),'[^0-9]','') AS DigitsOnlyPhone
FROM dbo.Customers;



/* Q4 NULL behavior: 11 payment rows, 10 non-NULL amounts */
SELECT COUNT(*) AS AllPaymentRows,COUNT(Amount) AS NonNullAmounts,
 AVG(Amount) AS AvgNonNullAmount,SUM(Amount) AS TotalNonNullAmount
FROM dbo.Payments;
