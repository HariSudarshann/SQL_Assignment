CREATE DATABASE LogisticsDB;
use LogisticsDB
DROP TABLE IF EXISTS Hubs;

CREATE TABLE Hubs (
    HubID INT PRIMARY KEY,
    HubName VARCHAR(50) NOT NULL,
    City VARCHAR(50),
    ParentHubID INT NULL,

    FOREIGN KEY (ParentHubID)
        REFERENCES Hubs(HubID)
);
drop table if exists hubss;
drop table if exists Carriers;

CREATE TABLE Carriers (
    CarrierID INT PRIMARY KEY,
    CarrierName VARCHAR(50) NOT NULL
);

CREATE TABLE Employeess (
    EmployeeID INT PRIMARY KEY,
    EmployeeName VARCHAR(50) NOT NULL,
    SupervisorID INT NULL,

    FOREIGN KEY (SupervisorID)
        REFERENCES Employees(EmployeeID)
);

CREATE TABLE Shipmentss (
    ShipmentID INT PRIMARY KEY,
    CustomerName VARCHAR(50),
    CarrierID INT,
    OriginHubID INT,
    DestinationHubID INT,
    ShippedDate DATE,
    ExpectedDate DATE,
    DeliveredDate DATE,
    ShippingCost DECIMAL(10,2),

    FOREIGN KEY (CarrierID)
        REFERENCES Carriers(CarrierID),

    FOREIGN KEY (OriginHubID)
        REFERENCES Hubs(HubID),

    FOREIGN KEY (DestinationHubID)
        REFERENCES Hubs(HubID)
);


INSERT INTO Hubs VALUES
(1, 'Central Depot', 'Chennai', NULL),
(2, 'North Hub', 'Vellore', 1),
(3, 'South Hub', 'Madurai', 1),
(4, 'West Hub', 'Coimbatore', 1),
(5, 'Regional Hub', 'Tirunelveli', 3),
(6, 'New Hub', 'Trichy', 2);

select * from hubs;

INSERT INTO Carriers VALUES (1,'FastTrack'),(2,'SpeedEx'),(3,'CargoPlus'),(4,'QuickShip');

select * from carriers;

INSERT INTO Employees VALUES (1,'Anita',NULL),(2,'Bala',1),(3,'Charan',1),(4,'Divya',2),(5,'Ezhil',2),(6,'Farah',3);

select * from employees;

INSERT INTO Shipments VALUES
(101,'Arun',1,1,2,'2026-09-03','2026-09-05','2026-09-05',500),
(102,'Bina',2,1,3,'2026-09-07','2026-09-09','2026-09-13',700),
(103,'Chetan',3,2,4,'2026-09-10','2026-09-12','2026-09-14',650),
(104,'Deepa',1,3,5,'2026-09-15','2026-09-17','2026-09-18',400),
(105,'Esha',2,1,4,'2026-09-20','2026-09-22','2026-09-27',800),
(106,'Farhan',3,4,2,'2026-09-24','2026-09-26','2026-09-26',550),
(107,'Gita',1,1,3,'2026-10-02','2026-10-04','2026-10-07',750),
(108,'Hari',2,2,5,'2026-10-06','2026-10-08','2026-10-08',600),
(109,'Isha',3,3,4,'2026-10-11','2026-10-13','2026-10-16',450),
(110,'Jai',1,4,1,'2026-10-17','2026-10-19','2026-10-19',900),
(111,'Kavi',2,1,5,'2026-10-22','2026-10-24',NULL,500),
(112,'Latha',3,2,3,'2026-10-25','2026-10-27','2026-10-29',650);

select * from shipments;
select * from hubs;
select * from carriers;
select * from employees;


--Question 1: Display all shipments with their carrier names

select s.ShipmentID, s.CustomerName, c.CarrierID,c.CarrierName
from Shipments s
join Carriers c on s.CarrierID = c.CarrierID

--Question 2: Find shipments delayed by more than two days

select s.ShipmentID, c.CarrierName , DATEDIFF(Day, s.ExpectedDate, s.DeliveredDate) AS DelayDays
from shipments s
join carriers c on s.CarrierID = c.CarrierID
where DATEDIFF(Day, s.ExpectedDate, s.DeliveredDate) > 2

--Question 3: Display all hubs and their outbound shipments

select h.HubID, h.HubName, s.ShipmentID, s.CustomerName
from Hubs h
left join Shipments s on h.HubID = s.OriginHubID

--Question 4: Find hubs without outbound shipments

select h.HubID, h.HubName,s.ShipmentID, s.CustomerName
from Hubs h
left join Shipments s on h.HubID = s.OriginHubID
where s.ShipmentID is null


select h.HubID, h.HubName,s.ShipmentID, s.CustomerName
from Hubs h
left join Shipments s on h.HubID = s.OriginHubID
where s.ShipmentID is null

--Question 5: Display employees with their supervisors

select e.EmployeeName , s.EmployeeName as Supervisor
from Employees e , Employees s
where e.SupervisorID = s.EmployeeID

SELECT
    e.EmployeeName,
    s.EmployeeName AS SupervisorName
FROM Employees e
LEFT JOIN Employees s
ON e.SupervisorID = s.EmployeeID;

--Question 6: Display all carriers and their shipments

select * from carriers c;
select * from shipments s;

select c.carrierID, c.CarrierName,s.shipmentID ,s.CustomerName , s.OriginHubID , s.DestinationHubID
from carriers c
full outer join shipments s on c.CarrierID = s.CarrierID;

--Question 7: Find total shipments handled by each carrier

select c.CarrierName, COUNT(s.ShipmentID) AS TotalShipments 
from Carriers c
left join Shipments s on c.CarrierID = s.CarrierID
group by c.CarrierName

--Question 8: Find total shipping cost for each carrier

select c.CarrierName , SUM(s.ShippingCost) AS TotalShippingCost
from Carriers c
inner join Shipments s on c.CarrierID = s.CarrierID
group by c.CarrierName

--Question 9: Display shipments with origin and destination hub names

select s.ShipmentID, s.CustomerName, h1.HubName as OriginHub, h2.HubName as DestinationHub
from Shipments s
join Hubs h1 on s.OriginHubID = h1.HubID
join Hubs h2 on s.DestinationHubID = h2.HubID

use LogisticsDB;

--Question 10: Find customers who have booked more than one shipment

select CustomerName, COUNT(ShipmentID) AS TotalShipments
from Shipments
group by CustomerName
having COUNT(ShipmentID) > 1;

--Use EXISTS, ANY and ALL with correlated subqueries to find carriers whose average delay is above the overall average.

-- Using Exists

select c.CarrierName , c.CarrierID from Carriers c
where exists (
    select 1 from Shipments s
    where s.CarrierID = c.CarrierID
    group by s.CarrierID
    having AVG(DATEDIFF(Day, s.ExpectedDate, s.DeliveredDate)) > (
        select AVG(DATEDIFF(Day, ExpectedDate, DeliveredDate)) from Shipments
        where DeliveredDate is not null
    )       
)

-- ANY METHOD
SELECT c.CarrierName,c.CarrierID
FROM Carriers c
WHERE (
    SELECT AVG(
        1.0 * DATEDIFF(DAY, s.ExpectedDate, s.DeliveredDate)
    )
    FROM Shipments s
    WHERE s.CarrierID = c.CarrierID
    AND s.DeliveredDate IS NOT NULL
) > ANY (
    SELECT AVG(
        1.0 * DATEDIFF(DAY, ExpectedDate, DeliveredDate)
    )
    FROM Shipments
    WHERE DeliveredDate IS NOT NULL
);

--ALL METHOD
SELECT c.CarrierName,c.CarrierID
FROM Carriers c
WHERE (
    SELECT AVG(
        1.0 * DATEDIFF(DAY, s.ExpectedDate, s.DeliveredDate)
    )
    FROM Shipments s
    WHERE s.CarrierID = c.CarrierID
    AND s.DeliveredDate IS NOT NULL
) > ALL (
    SELECT AVG(
        1.0 * DATEDIFF(DAY, ExpectedDate, DeliveredDate)
    )
    FROM Shipments
    WHERE DeliveredDate IS NOT NULL
);


--3 . Use UNION, INTERSECT and EXCEPT to compare the hubs served in two consecutive months.

--UNION

select destinationHubID from Shipments
where MONTH(ShippedDate) = 10

UNION

select destinationHubID from Shipments
where MONTH(ShippedDate) = 11

--INTERSECT

select destinationHubID from Shipments
where MONTH(ShippedDate) = 8

INTERSECT

select destinationHubID from Shipments
where MONTH(ShippedDate) = 9

--EXCEPT

select destinationHubID from Shipments
where year(ShippedDate) =2026
EXCEPT
select destinationHubID from Shipments
where year(ShippedDate) =2025


--4.Create a ranked performance report of carriers per region using RANK, DENSE_RANK and NTILE.

SELECT
    c.CarrierName,
    AVG(s.ShippingCost) AS AvgCost,

    RANK() OVER (
        ORDER BY AVG(s.ShippingCost) ASC
    ) AS Rank,

    DENSE_RANK() OVER (
        ORDER BY AVG(s.ShippingCost) ASC
    ) AS DRank,

    NTILE(2) OVER (
        ORDER BY AVG(s.ShippingCost) ASC
    ) AS PerformanceGroup

FROM Carriers c
JOIN Shipments s
ON c.CarrierID = s.CarrierID

GROUP BY c.CarrierID, c.CarrierName;

--5.Write a recursive CTE that lists the full chain of hub-to-hub routes from the central depot and rewrite three of the earlier answers as CTEs.

--1. Question 1 — Display all hub routes using Recursive CTE

WITH HubCTE AS
(
    SELECT HubID, HubName, ParentHubID
    FROM Hubs
    WHERE ParentHubID IS NULL

    UNION ALL

    SELECT h.HubID, h.HubName, h.ParentHubID
    FROM Hubs h
    JOIN HubCTE c
    ON h.ParentHubID = c.HubID
)
SELECT * FROM HubCTE;

select * from hubs;

-- Question 2 — Rewrite INNER JOIN using CTE
--Display shipments with their carrier names.

WITH ShipmentCTE AS
(
    SELECT
        s.ShipmentID,
        c.CarrierName
    FROM Shipments s
    JOIN Carriers c
    ON s.CarrierID = c.CarrierID
)
SELECT * FROM ShipmentCTE;

--Question 3 — Rewrite delayed shipments query using CTE
--Find shipments delayed by more than two days.

WITH DelayCTE AS
(
    SELECT
        ShipmentID,
        DATEDIFF(
            DAY, ExpectedDate, DeliveredDate
        ) AS DelayDays
    FROM Shipments
    WHERE DeliveredDate IS NOT NULL
)
SELECT *
FROM DelayCTE
WHERE DelayDays > 2;

--Question 4 — Rewrite total shipments per carrier using CTE

--Count how many shipments each carrier has handled

WITH CarrierCTE AS
(
    SELECT
        c.CarrierName,
        COUNT(s.ShipmentID) AS TotalShipments
    FROM Carriers c
    LEFT JOIN Shipments s
    ON c.CarrierID = s.CarrierID
    GROUP BY c.CarrierID, c.CarrierName
)
SELECT * FROM CarrierCTE;



--trial and error
use LogisticsDB;
select * from shipments;

set transaction isolation level serializable;
begin transaction;
select * from shipments where ShipmentID = 1001;
commit transaction;

begin transaction;
update carriers set CarrierName = 'FastTrack Express' where CarrierID = 1;

waitfor delay '00:00:10';

update carriers set CarrierName = 'Speedy Delivery' where CarrierID = 2;


--- view

use LogisticsDB;

GO

create view vw_ShipmentDetails AS
SELECT
    s.ShipmentID,
    s.CustomerName,
    s.OriginHubID
FROM Shipments s

select * from vw_ShipmentDetails;

--alter view 
alter view vw_ShipmentDetails AS
SELECT
    s.ShipmentID,
    s.CustomerName,     
    s.OriginHubID,
    s.DestinationHubID,
    s.ShippingCost
FROM Shipments s;

select * from vw_ShipmentDetails;

create or alter  view dbo.vw_UpdateCarrierName
with schemabinding
as
select CarrierID, CarrierName from dbo.Carriers;

select * from vw_UpdateCarrierName;
