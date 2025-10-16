-- ČR - HDP per capita YoY vs. mzdy a ceny (stejný rok)
WITH gdp AS (
  SELECT
    year,
    ROUND(CAST(gdp_per_capita AS numeric), 2) AS gdp_pc,
    ROUND(CAST( (gdp_per_capita / NULLIF(LAG(gdp_per_capita) OVER (ORDER BY year),0) - 1) * 100 AS numeric), 2) AS gdp_yoy
  FROM "t_Jana_Adamova_project_SQL_secondary_final"
  WHERE UPPER(country) IN ('CZECH REPUBLIC','CZECHIA')
),
w AS (
  SELECT
    year,
    value AS wage,
    ROUND(CAST( (value / NULLIF(LAG(value) OVER (ORDER BY year),0) - 1) * 100 AS numeric), 2) AS wage_yoy
  FROM "t_Jana_Adamova_project_SQL_primary_final"
  WHERE subject='wage' AND level='overall'
),
p AS (
  SELECT
    year,
    value AS food,
    ROUND(CAST( (value / NULLIF(LAG(value) OVER (ORDER BY year),0) - 1) * 100 AS numeric), 2) AS price_yoy
  FROM "t_Jana_Adamova_project_SQL_primary_final"
  WHERE subject='price' AND level='overall'
)
SELECT 
  gdp.year,
  gdp.gdp_yoy   AS gdp_yoy_pct,
  w.wage_yoy    AS wage_yoy_pct,
  p.price_yoy   AS price_yoy_pct
FROM gdp
LEFT JOIN w USING (year)
LEFT JOIN p USING (year)
WHERE gdp.gdp_yoy IS NOT NULL
ORDER BY gdp.year;

-- ČR - HDP per capita YoY vs. mzdy a ceny s ročním zpožděním (lag-1)
WITH gdp AS (
  SELECT
    year,
    ROUND(CAST( (gdp_per_capita / NULLIF(LAG(gdp_per_capita) OVER (ORDER BY year),0) - 1) * 100 AS numeric), 2) AS gdp_yoy
  FROM "t_Jana_Adamova_project_SQL_secondary_final"
  WHERE UPPER(country) IN ('CZECH REPUBLIC','CZECHIA')
),
w AS (
  SELECT
    year,
    ROUND(CAST( (value / NULLIF(LAG(value) OVER (ORDER BY year),0) - 1) * 100 AS numeric), 2) AS wage_yoy
  FROM "t_Jana_Adamova_project_SQL_primary_final"
  WHERE subject='wage' AND level='overall'
),
p AS (
  SELECT
    year,
    ROUND(CAST( (value / NULLIF(LAG(value) OVER (ORDER BY year),0) - 1) * 100 AS numeric), 2) AS price_yoy
  FROM "t_Jana_Adamova_project_SQL_primary_final"
  WHERE subject='price' AND level='overall'
),
base AS (
  SELECT 
    gdp.year,
    LAG(gdp.gdp_yoy) OVER (ORDER BY gdp.year) AS gdp_yoy_prev_year,
    w.wage_yoy,
    p.price_yoy
  FROM gdp
  LEFT JOIN w USING (year)
  LEFT JOIN p USING (year)
)
SELECT
  year,
  ROUND(gdp_yoy_prev_year::numeric, 2) AS gdp_yoy_prev_year,
  wage_yoy  AS wage_yoy_pct,
  price_yoy AS price_yoy_pct
FROM base
WHERE gdp_yoy_prev_year IS NOT NULL
ORDER BY year;

-- Rozšíření o evropské země
-- Všechny evropské země - HDP per capita YoY (stejný rok)
WITH g AS (
  SELECT
    country,
    year,
    ROUND(CAST(gdp_per_capita AS numeric), 2) AS gdp_pc,
    ROUND(CAST(
      (gdp_per_capita / NULLIF(LAG(gdp_per_capita) OVER (PARTITION BY country ORDER BY year), 0) - 1) * 100
      AS numeric), 2) AS gdp_yoy
  FROM "t_Jana_Adamova_project_SQL_secondary_final"
  WHERE year BETWEEN 2006 AND 2018
)
SELECT country, year, gdp_pc, gdp_yoy
FROM g
WHERE gdp_yoy IS NOT NULL
ORDER BY country, year;

-- Všechny evropské země - HDP YoY s ročním zpožděním (lag-1)
WITH base AS (
  SELECT
    country,
    year,
    ROUND(CAST(
      (gdp_per_capita / NULLIF(LAG(gdp_per_capita) OVER (PARTITION BY country ORDER BY year), 0) - 1) * 100
      AS numeric), 2) AS gdp_yoy
  FROM "t_Jana_Adamova_project_SQL_secondary_final"
  WHERE year BETWEEN 2006 AND 2018
),
lagged AS (
  SELECT
    country,
    year,
    LAG(gdp_yoy) OVER (PARTITION BY country ORDER BY year) AS gdp_yoy_prev_year
  FROM base
)
SELECT country, year,
       ROUND(gdp_yoy_prev_year::numeric, 2) AS gdp_yoy_prev_year
FROM lagged
WHERE gdp_yoy_prev_year IS NOT NULL
ORDER BY country, year;

-- Evropský průměr, min, max HDP YoY za každý rok
WITH per_ctry AS (
  SELECT
    country,
    year,
    ROUND(CAST(
      (gdp_per_capita / NULLIF(LAG(gdp_per_capita) OVER (PARTITION BY country ORDER BY year), 0) - 1) * 100
      AS numeric), 2) AS gdp_yoy
  FROM "t_Jana_Adamova_project_SQL_secondary_final"
  WHERE year BETWEEN 2006 AND 2018
)
SELECT
  year,
  ROUND(AVG(gdp_yoy), 2) AS avg_gdp_yoy_europe,
  ROUND(MIN(gdp_yoy), 2) AS min_gdp_yoy,
  ROUND(MAX(gdp_yoy), 2) AS max_gdp_yoy,
  COUNT(*)               AS countries_reporting
FROM per_ctry
WHERE gdp_yoy IS NOT NULL
GROUP BY year
ORDER BY year;





