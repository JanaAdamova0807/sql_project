-- Změna mezd po odvětvích mezi prvním a posledním rokem + kolikrát meziročně klesly
-- Řádky s years_with_decline > 0 ukazují odvětví, kde se v některých letech mzdy snížily.

-- Sloupec total_change_pct porovnává první vs poslední rok.
WITH w AS (
  SELECT year, code AS industry, name AS industry_name, value AS avg_wage
  FROM "t_Jana_Adamova_project_SQL_primary_final"
  WHERE subject='wage' AND level='industry'
),
yoy AS (
  SELECT
    industry,
    year,
    (avg_wage / LAG(avg_wage) OVER (PARTITION BY industry ORDER BY year) - 1) * 100 AS yoy_pct
  FROM w
)
SELECT
  w.industry,
  MAX(w.industry_name) AS industry_name,
  MIN(w.year) AS year_from,
  MAX(w.year) AS year_to,
  ROUND(
    (MAX(CASE WHEN w.year = (SELECT MAX(year) FROM w) THEN w.avg_wage END) /
     MAX(CASE WHEN w.year = (SELECT MIN(year) FROM w) THEN w.avg_wage END) - 1) * 100
  , 2) AS total_change_pct,
  SUM(CASE WHEN yoy.yoy_pct < 0 THEN 1 ELSE 0 END) AS years_with_decline
FROM w
LEFT JOIN yoy ON w.industry = yoy.industry AND w.year = yoy.year
GROUP BY w.industry
ORDER BY years_with_decline DESC, total_change_pct ASC;