--I. ANALÝZA A PŘÍPRAVA DAT

--Kolik dat existuje pro fyzický (100) a přepočtený (200) průměr mezd v czechia_payroll
SELECT
	cp.calculation_code, 
	COUNT(*)
FROM czechia_payroll cp
WHERE cp.value_type_code = 5958
GROUP BY calculation_code;

--Zjištění NULL hodnot v tabulce czechia_payroll
SELECT 
    COUNT(*) AS total_rows,
    COUNT(*) FILTER (WHERE value IS NULL)                AS null_value,
    COUNT(*) FILTER (WHERE industry_branch_code IS NULL) AS null_industry_branch,
    COUNT(*) FILTER (WHERE payroll_year IS NULL)         AS null_year,
    COUNT(*) FILTER (WHERE payroll_quarter IS NULL)      AS null_quarter
FROM czechia_payroll
WHERE value_type_code = 5958
  AND calculation_code = 200
  AND unit_code = 200;

--Kde přesně vznikají NULL v industry_branch_code (po rocích/kvartálech)
SELECT 
  payroll_year,
  payroll_quarter,
  COUNT(*) AS rows_null_industry
FROM czechia_payroll
WHERE value_type_code = 5958
  AND calculation_code = 200
  AND unit_code = 200
  AND industry_branch_code IS NULL
GROUP BY payroll_year, payroll_quarter
ORDER BY payroll_year, payroll_quarter;

-- Přehled pokrytí roků v tabulkách czechia_payroll a czechia_price
WITH years_payroll AS (
  SELECT DISTINCT payroll_year::int AS year
  FROM czechia_payroll
  WHERE value_type_code = 5958
    AND value IS NOT NULL AND value > 0
),
years_price AS (
  SELECT DISTINCT EXTRACT(YEAR FROM date_from::timestamp)::int AS year
  FROM czechia_price
  WHERE value IS NOT NULL AND value > 0
)
SELECT 
  COALESCE(p.year, pr.year) AS year,
  (p.year  IS NOT NULL)     AS has_payroll,
  (pr.year IS NOT NULL)     AS has_price
FROM years_payroll p
FULL JOIN years_price pr USING (year)
ORDER BY year;

--Průnik roků (budoucí „common_years“ pro finální tabulku)
WITH years_payroll AS (
  SELECT DISTINCT payroll_year::int AS year
  FROM czechia_payroll
  WHERE value_type_code = 5958
    AND value IS NOT NULL AND value > 0
),
years_price AS (
  SELECT DISTINCT EXTRACT(YEAR FROM date_from::timestamp)::int AS year
  FROM czechia_price
  WHERE value IS NOT NULL AND value > 0
)
SELECT y.year
FROM (SELECT year FROM years_payroll
      INTERSECT
      SELECT year FROM years_price) y
ORDER BY y.year;

--NULL hodnoty v tabulce czechia_price
SELECT 
  COUNT(*) AS total_rows,
  SUM(CASE WHEN id IS NULL THEN 1 ELSE 0 END)            AS null_id,
  SUM(CASE WHEN value IS NULL THEN 1 ELSE 0 END)         AS null_value,
  SUM(CASE WHEN category_code IS NULL THEN 1 ELSE 0 END) AS null_category_code,
  SUM(CASE WHEN date_from IS NULL THEN 1 ELSE 0 END)     AS null_date_from,
  SUM(CASE WHEN date_to IS NULL THEN 1 ELSE 0 END)       AS null_date_to,
  SUM(CASE WHEN region_code IS NULL THEN 1 ELSE 0 END)   AS null_region_code
FROM czechia_price;

--Počet celorepublikových hodnot (region_code IS NULL) pro každou kategorii v letech 2006–2018
SELECT 
  c.category_code,
  cat.name AS category_name,
  COUNT(*) AS total_rows,
  SUM(CASE WHEN c.region_code IS NULL THEN 1 ELSE 0 END) AS null_region_rows,
  ROUND(100.0 * SUM(CASE WHEN c.region_code IS NULL THEN 1 ELSE 0 END) / COUNT(*), 2) AS null_region_pct
FROM czechia_price c
JOIN czechia_price_category cat ON cat.code = c.category_code
WHERE c.value IS NOT NULL
  AND c.value > 0
  AND EXTRACT(YEAR FROM c.date_from::timestamp) BETWEEN 2006 AND 2018
GROUP BY c.category_code, cat.name
ORDER BY null_region_rows DESC;


--II. TVORBA PRIMÁRNÍ TABULKY
-- Smazání staré tabulky
DROP TABLE IF EXISTS t_Jana_Adamova_project_SQL_primary_final;

CREATE TABLE t_Jana_Adamova_project_SQL_primary_final AS
WITH
filtered_wages AS ( 					-- Mzdy - očištění a příprava
    SELECT 
        p.payroll_year::int AS year,
        NULLIF(TRIM(p.industry_branch_code::text), '') AS industry_code,
        p.value::numeric AS wage
    FROM czechia_payroll p
    WHERE p.value_type_code = 5958       -- průměrná hrubá mzda
      AND p.calculation_code = 200       -- přepočtený průměr
      AND p.unit_code = 200
      AND p.value IS NOT NULL 
      AND p.value > 0
      AND p.payroll_year BETWEEN 2006 AND 2018
),
industry_dict AS (
    SELECT 
        NULLIF(TRIM(code::text), '') AS industry_code,
        TRIM(name::text) AS industry_name
    FROM czechia_payroll_industry_branch
    WHERE code IS NOT NULL AND TRIM(code::text) <> ''
),
wages_by_industry AS (
    SELECT 
        fw.year,
        CASE WHEN fw.industry_code IS NULL THEN 'overall' ELSE 'industry' END AS lvl,
        fw.industry_code,
        COALESCE(di.industry_name, '(celé hospodářství)') AS industry_name,
        ROUND(AVG(fw.wage)::numeric, 2) AS avg_gross_wage
    FROM filtered_wages fw
    LEFT JOIN industry_dict di ON fw.industry_code = di.industry_code
    GROUP BY 
        fw.year,
        CASE WHEN fw.industry_code IS NULL THEN 'overall' ELSE 'industry' END,
        fw.industry_code,
        di.industry_name
),
filtered_prices AS (  						-- Ceny - očištění a příprava
    SELECT 
        EXTRACT(YEAR FROM c.date_from)::int AS year,
        NULLIF(TRIM(c.category_code::text), '') AS category_code,
        c.value::numeric AS price
    FROM czechia_price c
    WHERE c.region_code IS NULL            -- celostátní průměr
      AND c.value IS NOT NULL 
      AND c.value > 0
      AND EXTRACT(YEAR FROM c.date_from)::int BETWEEN 2006 AND 2018
),
category_dict AS (
    SELECT 
        NULLIF(TRIM(code::text), '') AS category_code,
        TRIM(name::text) AS category_name
    FROM czechia_price_category
    WHERE code IS NOT NULL AND TRIM(code::text) <> ''
),
prices_by_category AS (
    SELECT 
        fp.year,
        fp.category_code,
        COALESCE(cd.category_name, fp.category_code) AS category_name,
        ROUND(AVG(fp.price)::numeric, 2) AS avg_price
    FROM filtered_prices fp
    LEFT JOIN category_dict cd USING (category_code)
    GROUP BY fp.year, fp.category_code, cd.category_name
),
prices_overall AS (
    SELECT 
        year,
        ROUND(AVG(avg_price)::numeric, 2) AS avg_food_price
    FROM prices_by_category
    GROUP BY year
),
common_years AS (   -- Společné roky (mzdy × ceny)
    SELECT DISTINCT w.year
    FROM wages_by_industry w
    JOIN prices_overall p USING (year)
    WHERE w.industry_code IS NULL
)
SELECT  									-- Výstupní sjednocení
    cy.year,
    'wage' AS subject,
    w.lvl  AS level,
    COALESCE(w.industry_code, 'ALL') AS code,
    COALESCE(w.industry_name, '(celé hospodářství)') AS name,
    w.avg_gross_wage AS value,
    'CZK/month' AS unit
FROM common_years cy
JOIN wages_by_industry w USING (year)

UNION ALL

SELECT 
    cy.year,
    'price' AS subject,
    'overall' AS level,
    'ALL' AS code,
    'All categories' AS name,
    po.avg_food_price AS value,
    'CZK/unit' AS unit
FROM common_years cy
JOIN prices_overall po USING (year)

UNION ALL

SELECT 
    cy.year,
    'price' AS subject,
    'category' AS level,
    pc.category_code AS code,
    pc.category_name AS name,
    ROUND(pc.avg_price::numeric, 2) AS value,
    CASE 
        WHEN pc.category_code = '114201' THEN 'CZK/l'   -- Mléko polotučné (1 l)
        WHEN pc.category_code = '111301' THEN 'CZK/kg'  -- Chléb konzumní (1 kg)
        ELSE 'CZK/unit'
    END AS unit
FROM common_years cy
JOIN prices_by_category pc USING (year);


-- Kontroly
SELECT * FROM "t_Jana_Adamova_project_SQL_primary_final";

SELECT subject, level, COUNT(*) AS rows
FROM "t_Jana_Adamova_project_SQL_primary_final"
WHERE subject = 'wage'
GROUP BY subject, level
ORDER BY level;

SELECT COUNT(*) FROM "t_Jana_Adamova_project_SQL_primary_final";
SELECT *
FROM "t_Jana_Adamova_project_SQL_primary_final"
ORDER BY year, subject, level, code
LIMIT 50;

