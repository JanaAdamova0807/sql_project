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

--Zahodí dříve vytvořenou tabulku
DROP TABLE IF EXISTS "t_Jana_Adamova_project_SQL_primary_final";

--Vytvoření prázdné finální tabulky 
CREATE TABLE "t_Jana_Adamova_project_SQL_primary_final" (
  year    int    NOT NULL,
  subject text   NOT NULL,   -- 'wage' | 'price'
  level   text   NOT NULL,   -- 'overall' | 'industry' | 'category'
  code    text   NOT NULL,   -- 'ALL' nebo kód odvětví/kategorie
  name    text   NOT NULL,   -- název odvětví/kategorie (nebo All …)
  value   numeric(18,2) NOT NULL,
  unit    text   NOT NULL
);

-- kontrola vytvoření tabulky
SELECT * FROM "t_Jana_Adamova_project_SQL_primary_final";


-- 1. Dočasné tabulky – payroll (filtry + agregace)

-- A. Surová payroll data (vyfiltrovaná)
DROP TABLE IF EXISTS tmp_wages_raw;
CREATE TEMP TABLE tmp_wages_raw AS
SELECT 
  p.payroll_year::int AS year,
  NULLIF(TRIM(p.industry_branch_code::text), '') AS industry_code,
  p.value::numeric AS wage
FROM czechia_payroll p
WHERE p.value IS NOT NULL 
  AND p.value > 0
  AND p.value_type_code = 5958          -- průměrná hrubá mzda
  AND p.calculation_code = 200          -- přepočtený
  AND p.unit_code = 200 
  AND p.payroll_year BETWEEN 2006 AND 2018;

--kontrola vytvoření tabulky
SELECT COUNT(*) FROM tmp_wages_raw;

-- B. Číselník odvětví (kód -> název)
DROP TABLE IF EXISTS tmp_ind_dict;
CREATE TEMP TABLE tmp_ind_dict AS
SELECT 
  NULLIF(TRIM(code::text), '') AS industry_code,
  TRIM(name::text)             AS industry_name
FROM czechia_payroll_industry_branch
WHERE code IS NOT NULL AND TRIM(code::text) <> '';

--kontrola vytvoření tabulky
SELECT * FROM tmp_ind_dict;

--C. Hodnoty agregovány na úroveň rok × odvětví (pro industry) a rok × celé hospodářství (pro overall).
DROP TABLE IF EXISTS tmp_wages_by_industry;
CREATE TEMP TABLE tmp_wages_by_industry AS
SELECT 
  wr.year,
  CASE 
    WHEN wr.industry_code IS NULL THEN 'overall'
    ELSE 'industry'
  END AS level,
  wr.industry_code,
  COALESCE(di.industry_name, '(celé hospodářství)') AS industry_name,
  ROUND(AVG(wr.wage)::numeric, 2) AS avg_gross_wage
FROM tmp_wages_raw wr
LEFT JOIN tmp_ind_dict di
  ON wr.industry_code = di.industry_code
GROUP BY wr.year, level, wr.industry_code, di.industry_name
ORDER BY wr.year, level;

--kontrola vytvoření tabulky
SELECT * FROM tmp_wages_by_industry; 


--2. Dočasné tabulky - prices

--A. Surová data cen (celostátní)
DROP TABLE IF EXISTS tmp_prices_raw;
CREATE TEMP TABLE tmp_prices_raw AS
SELECT 
  EXTRACT(YEAR FROM c.date_from::timestamp)::int AS year,
  NULLIF(TRIM(c.category_code::text), '')        AS category_code,
  c.value::numeric                                AS price
FROM czechia_price c
WHERE c.value IS NOT NULL 
  AND c.value > 0
  AND c.region_code IS NULL                       -- celorepublikový průměr
  AND EXTRACT(YEAR FROM c.date_from::timestamp)::int BETWEEN 2006 AND 2018;

-- Kontroly
SELECT COUNT(*) AS rows_tmp_prices_raw FROM tmp_prices_raw;
SELECT MIN(year) AS min_year, MAX(year) AS max_year FROM tmp_prices_raw;
SELECT COUNT(*) FILTER (WHERE category_code IS NULL) AS null_category_codes FROM tmp_prices_raw;

-- B. Číselník kategorií
DROP TABLE IF EXISTS tmp_cat_dict;
CREATE TEMP TABLE tmp_cat_dict AS
SELECT 
  NULLIF(TRIM(code::text), '') AS category_code,
  TRIM(name::text)             AS category_name
FROM czechia_price_category
WHERE code IS NOT NULL AND TRIM(code::text) <> '';

-- Kontrola
SELECT COUNT(*) AS rows_tmp_cat_dict FROM tmp_cat_dict;

-- C. Průměrné ceny po kategoriích a roce
DROP TABLE IF EXISTS tmp_prices_by_category;
CREATE TEMP TABLE tmp_prices_by_category AS
SELECT 
  pr.year,
  pr.category_code,
  COALESCE(cd.category_name, pr.category_code) AS category_name,
  ROUND(AVG(pr.price)::numeric, 2) AS avg_price
FROM tmp_prices_raw pr
LEFT JOIN tmp_cat_dict cd USING (category_code)
GROUP BY pr.year, pr.category_code, COALESCE(cd.category_name, pr.category_code);

-- Kontroly
SELECT COUNT(*) AS rows_tmp_prices_by_category FROM tmp_prices_by_category;
SELECT year, COUNT(*) AS categories_in_year
FROM tmp_prices_by_category
GROUP BY year
ORDER BY year;
SELECT 
  COUNT(*) FILTER (WHERE category_code IS NULL) AS null_code,
  COUNT(*) FILTER (WHERE category_name IS NULL) AS null_name
FROM tmp_prices_by_category;

-- D. Celkový průměr cen za rok
DROP TABLE IF EXISTS tmp_prices_overall;
CREATE TEMP TABLE tmp_prices_overall AS
SELECT 
  year,
  ROUND(AVG(avg_price)::numeric, 2) AS avg_food_price
FROM tmp_prices_by_category
GROUP BY year;

-- Kontroly
SELECT COUNT(*) AS rows_tmp_prices_overall FROM tmp_prices_overall;
SELECT * FROM tmp_prices_overall ORDER BY year;

-- 3. Dočasné tabulky - společné roky (mzdy x ceny) 

DROP TABLE IF EXISTS tmp_common_years;
CREATE TEMP TABLE tmp_common_years AS
SELECT DISTINCT
    w.year
FROM tmp_wages_by_industry w
JOIN tmp_prices_overall p
    ON w.year = p.year
WHERE w.industry_code IS NULL   -- celkové mzdy (za celé hospodářství)
ORDER BY w.year;

-- Kontrola
SELECT * FROM tmp_common_years ORDER BY year;

-- 4. Naplnění finální tabulky

DELETE FROM "t_Jana_Adamova_project_SQL_primary_final";

-- A. Mzdy - celohospodářský průměr a podle odvětví
INSERT INTO "t_Jana_Adamova_project_SQL_primary_final"
  (year, subject, level, code, name, value, unit)
SELECT
  cy.year,
  'wage'                                  AS subject,
  w.level                                  AS level,                   -- 'overall' | 'industry'
  COALESCE(w.industry_code, 'ALL')         AS code,                    -- 'ALL' pro celé hospodářství
  COALESCE(w.industry_name, '(celé hospodářství)') AS name,            -- popisek pro overall
  w.avg_gross_wage                         AS value,
  'CZK/month'                              AS unit
FROM tmp_common_years cy
JOIN tmp_wages_by_industry w
  ON w.year = cy.year

-- Kontrola
SELECT subject, level, COUNT(*) AS rows
FROM "t_Jana_Adamova_project_SQL_primary_final"
WHERE subject = 'wage'
GROUP BY subject, level
ORDER BY level;


-- B. Ceny - celkový průměr
INSERT INTO "t_Jana_Adamova_project_SQL_primary_final"
  (year, subject, level, code, name, value, unit)
SELECT 
  cy.year,
  'price', 'overall', 'ALL', 'All categories',
  po.avg_food_price,                -- už zaokrouhlené na 2
  'CZK/unit'
FROM tmp_common_years cy
JOIN tmp_prices_overall po ON po.year = cy.year;

-- C. Ceny - podle kategorií
INSERT INTO "t_Jana_Adamova_project_SQL_primary_final"
  (year, subject, level, code, name, value, unit)
SELECT 
  cy.year,
  'price', 'category',
  pc.category_code,
  pc.category_name,
  ROUND(pc.avg_price::numeric, 2) AS value,
  CASE 
    WHEN pc.category_code = '114201' THEN 'CZK/l'   -- Mléko polotučné pasterované (1 l)
    WHEN pc.category_code = '111301' THEN 'CZK/kg'  -- Chléb konzumní kmínový (1 kg)
    ELSE 'CZK/unit'
  END AS unit
FROM tmp_common_years cy
JOIN tmp_prices_by_category pc ON pc.year = cy.year;

-- Kontrola
SELECT COUNT(*) FROM "t_Jana_Adamova_project_SQL_primary_final";
SELECT *
FROM "t_Jana_Adamova_project_SQL_primary_final"
ORDER BY year, subject, level, code
LIMIT 50;

