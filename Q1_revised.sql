-- Změna mezd po odvětvích mezi prvním a posledním rokem + kolikrát meziročně klesly
-- Řádky s years_with_decline > 0 ukazují odvětví, kde se v některých letech mzdy snížily.

-- Sloupec total_change_pct porovnává první vs poslední rok.
WITH wages_industry AS (
  SELECT
    year,
    code  AS industry_code,
    name  AS industry_name,
    value AS avg_wage
  FROM t_Jana_Adamova_project_SQL_primary_final
  WHERE subject = 'wage' AND level = 'industry'
),
year_bounds AS (										-- Jednorázově spočítáme hranice období (min/max rok) pro všechna odvětví
  SELECT MIN(year) AS min_year, MAX(year) AS max_year
  FROM wages_industry
),
wage_yoy AS (											-- Meziroční změna v % pro každé odvětví
  SELECT
    industry_code,
    year,
    (avg_wage / LAG(avg_wage) OVER (PARTITION BY industry_code ORDER BY year) - 1) * 100.0 AS yoy_pct
  FROM wages_industry
),
wage_at_bounds AS (										-- Mzda v prvním a posledním roce (podle globálních hranic období)
  SELECT
    wi.industry_code,
    MAX(wi.industry_name) AS industry_name,
    MAX(wi.avg_wage) FILTER (WHERE wi.year = yb.min_year) AS wage_first,
    MAX(wi.avg_wage) FILTER (WHERE wi.year = yb.max_year) AS wage_last
  FROM wages_industry wi
  CROSS JOIN year_bounds yb
  GROUP BY wi.industry_code
),
declines_per_industry AS (								-- Počet let s poklesem mzdy v daném odvětví
  SELECT
    industry_code,
    SUM(CASE WHEN yoy_pct < 0 THEN 1 ELSE 0 END) AS years_with_decline
  FROM wage_yoy
  GROUP BY industry_code
)
SELECT
  wab.industry_code                                   AS industry,
  wab.industry_name,
  yb.min_year                                         AS year_from,
  yb.max_year                                         AS year_to,
  ROUND( (wab.wage_last / NULLIF(wab.wage_first, 0) - 1) * 100.0, 2 ) AS total_change_pct,
  COALESCE(dpi.years_with_decline, 0)                 AS years_with_decline
FROM wage_at_bounds wab
CROSS JOIN year_bounds yb
LEFT JOIN declines_per_industry dpi USING (industry_code)
ORDER BY years_with_decline DESC, total_change_pct ASC;