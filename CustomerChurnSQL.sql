SELECT 
	COUNT(*) AS TotalCustomers,
	SUM(CASE
		WHEN customerID IS NULL THEN 1 ELSE 0 END) AS NullCustomers,
	SUM(CASE
		WHEN Churn IS NULL THEN 1 ELSE 0 END) AS NullChurn,
	SUM(CASE
		WHEN TotalCharges IS NULL THEN 1 ELSE 0 END) AS NullTotalCharges
FROM CustomerChurn



--CHURNED CUSTOMERS AND CHURN RATE
SELECT 
	Churn,
	COUNT(*) AS ChurnedCustomer,
	CAST(ROUND(COUNT(*) * 100.0/(SELECT COUNT(*) FROM CustomerChurn),2)
	AS DECIMAL(10,2)) AS ChurnRate
FROM CustomerChurn
GROUP BY Churn
ORDER BY Churn



--CHURN BY TENURE
SELECT 
	CASE
		WHEN tenure <= 6 THEN '0-6 months'
		WHEN tenure <= 12 THEN '6-12 months'
		WHEN tenure <= 24 THEN '1-2 years'
		WHEN tenure <= 36 THEN '2-3 years'
		ELSE '3+ years'
	END AS TenureGroup,
	COUNT(*) AS TotalCustomers,
	SUM(CASE 
			WHEN Churn = 1 THEN 1 ELSE 0 END) AS ChurnedCustomers,
	CAST(ROUND(SUM(CASE 
			WHEN Churn = 1 THEN 1 ELSE 0 END) * 100.0/ COUNT(*),2)
	AS DECIMAL(10,2)) AS ChurnRate
FROM CustomerChurn
GROUP BY CASE
			WHEN tenure <= 6 THEN '0-6 months'
			WHEN tenure <= 12 THEN '6-12 months'
			WHEN tenure <= 24 THEN '1-2 years'
			WHEN tenure <= 36 THEN '2-3 years'
			ELSE '3+ years'
		END 
ORDER BY MIN(Tenure)




--CHURN BY CONTRACT TYPE
SELECT 
	Contract,
	COUNT(*) AS TotalCustomers,
	SUM(CASE
			WHEN Churn = 1 THEN 1 ELSE 0 END) AS ChurnedCustomers,
	CAST(ROUND(SUM(CASE
			WHEN Churn = 1 THEN 1 ELSE 0 END) * 100.0/ COUNT(*),2)
			AS DECIMAL(10,2)) AS ChurnRate
FROM CustomerChurn
GROUP BY Contract



--CHURN BY INTERNET SERVICE TYPE
SELECT 
	InternetService,
	COUNT(*) AS TotalCustomers,
	SUM(CASE
			WHEN Churn = 1 THEN 1 ELSE 0 END) AS ChurnedCustomers,
	CAST(ROUND(SUM(CASE
			WHEN Churn = 1 THEN 1 ELSE 0 END) * 100.0/ COUNT(*),2)
			AS DECIMAL(10,2)) AS ChurnRate
FROM CustomerChurn
GROUP BY InternetService



--CHURN BY MONTHLY CHARGES
SELECT 
	CASE
		WHEN MonthlyCharges < 50 THEN '$0 - 50'
		WHEN MonthlyCharges < 100 THEN '$50-100'
		ELSE '$100+'
	END AS ChargeRange,
	COUNT(*) AS TotalCustomers,
	SUM(CASE
			WHEN Churn = 1 THEN 1 ELSE 0 END) AS ChurnedCustomers,
	CAST(ROUND(SUM(CASE
			WHEN Churn = 1 THEN 1 ELSE 0 END) * 100.0/ COUNT(*),2)
			AS DECIMAL(10,2)) AS ChurnRate
FROM CustomerChurn
GROUP BY CASE
			WHEN MonthlyCharges < 50 THEN '$0 - 50'
			WHEN MonthlyCharges < 100 THEN '$50-100'
			ELSE '$100+'
		END
ORDER BY ChurnRate DESC



--CHURN RATE FOR SENIOR CITIZENS
SELECT 
	SeniorCitizen,
	COUNT(*) AS TotalCustomer,
	SUM(CASE
			WHEN Churn = 1 THEN 1 ELSE 0 END) AS ChurnedCustomer,
	CAST(ROUND(SUM(CASE
			WHEN churn = 1 THEN 1 ELSE 0 END)* 100.0/ COUNT(*),2)
			AS DECIMAL(10,2)) AS ChurnRate
FROM CustomerChurn
GROUP BY SeniorCitizen



--CHURNED CUSTOMER REVENUE
SELECT 
	CASE
		WHEN tenure <= 6 THEN '0-6 months'
		WHEN tenure <= 12 THEN '6-12 months'
		WHEN tenure <= 24 THEN '1-2 years'
		WHEN tenure <= 36 THEN '2-3 years'
		ELSE '3+ years'
	END AS TenureGroup, 
	COUNT(*) AS ChurnedCustomers,
	CAST(SUM(MonthlyCharges) AS DECIMAL(10,2)) AS MonthlyRevenue,
	CAST(SUM(MonthlyCharges) * 12 AS DECIMAL(10,2)) AS AnnualRevenue
FROM CustomerChurn
WHERE Churn = 1
GROUP BY CASE
		WHEN tenure <= 6 THEN '0-6 months'
		WHEN tenure <= 12 THEN '6-12 months'
		WHEN tenure <= 24 THEN '1-2 years'
		WHEN tenure <= 36 THEN '2-3 years'
		ELSE '3+ years'
	END
ORDER BY AnnualRevenue DESC



--CUSTOMERS AT RISK
WITH VIPCustomers AS (
	SELECT 
		customerID,
		CAST(MonthlyCharges AS DECIMAL(10,2)) AS MonthlyCharges,
		tenure,
		Contract,
		Churn,
		NTILE(5) OVER(ORDER BY CAST(MonthlyCharges AS DECIMAL(10,2)) DESC) AS CustomerQuartile
	FROM CustomerChurn
),
RiskAssessment AS (
	SELECT 
		customerID,
		MonthlyCharges,
		tenure,
		Contract,
		CASE
			WHEN tenure <= 6 AND Contract = 'Month-to-month' THEN 'CRITICAL'
			WHEN tenure BETWEEN 7 AND 12 AND Contract = 'Month-to-month' THEN 'HIGH'
			WHEN tenure <= 6 AND Contract != 'Month-to-month' THEN 'MEDIUM'
			WHEN tenure >= 12 AND Contract = 'Month-to-month' THEN 'MEDIUM'
			ELSE 'LOW'
		END AS RiskLevel
	FROM VIPCustomers
	WHERE Churn = 0 AND CustomerQuartile = 1
),
VIPAtRiskRanked AS (
	SELECT 
		customerID,
		MonthlyCharges,
		tenure,
		Contract,
		RiskLevel,
		CAST(ROUND(MonthlyCharges * 12,2) AS DECIMAL(10,2)) AS AnnualRevenue,
		DENSE_RANK() OVER(PARTITION BY RiskLevel ORDER BY MonthlyCharges DESC)
		AS PriorityRank
	FROM RiskAssessment
	WHERE RiskLevel IN ('CRITICAL','HIGH','MEDIUM')
)
SELECT TOP 15 *
FROM VIPAtRiskRanked
ORDER BY 
	CASE RiskLevel
		WHEN 'CRITICAL' THEN 1
		WHEN 'HIGH' THEN 2
		ELSE 3
	END,
	PriorityRank