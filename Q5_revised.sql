-- ČR - HDP per capita YoY vs. mzdy a ceny (stejný rok)
WITH gdp_cz AS (
  SELECT
    year,
    ROUND(CAST(gdp_per_capita AS NUMERIC), 2) AS gdp_pc,
    ROUND(
      CAST(
        (gdp_per_capita / NULLIF(LAG(gdp_per_capita) OVER (ORDER BY year), 0) - 1) * 100
        AS NUMERIC
      ), 2
    ) AS gdp_yoy
  FROM "t_Jana_Adamova_project_SQL_secondary_final"
  WHERE UPPER(country) IN ('CZECH REPUBLIC', 'CZECHIA')
),
wages_overall AS (
  SELECT
    year,
    value::NUMERIC AS wage,
    ROUND(
      CAST(
        (value / NULLIF(LAG(value) OVER (ORDER BY year), 0) - 1) * 100
        AS NUMERIC
      ), 2
    ) AS wage_yoy
  FROM "t_Jana_Adamova_project_SQL_primary_final"
  WHERE subject = 'wage' AND level = 'overall'
),
prices_overall AS (
  SELECT
    year,
    value::NUMERIC AS food,
    ROUND(
      CAST(
        (value / NULLIF(LAG(value) OVER (ORDER BY year), 0) - 1) * 100
        AS NUMERIC
      ), 2
    ) AS price_yoy
  FROM "t_Jana_Adamova_project_SQL_primary_final"
  WHERE subject = 'price' AND level = 'overall'
)
SELECT
  g.year,
  g.gdp_yoy   AS gdp_yoy_pct,
  w.wage_yoy  AS wage_yoy_pct,
  p.price_yoy AS price_yoy_pct
FROM gdp_cz g
LEFT JOIN wages_overall  w ON w.year = g.year
LEFT JOIN prices_overall p ON p.year = g.year
WHERE g.gdp_yoy IS NOT NULL
ORDER BY g.year;

-- ČR - HDP per capita YoY vs. mzdy a ceny s ročním zpožděním (lag-1)
WITH gdp_cz_yoy AS (
  SELECT
    year,
    ROUND(
      CAST(
        (gdp_per_capita / NULLIF(LAG(gdp_per_capita) OVER (ORDER BY year), 0) - 1) * 100
        AS NUMERIC
      ), 2
    ) AS gdp_yoy
  FROM "t_Jana_Adamova_project_SQL_secondary_final"
  WHERE UPPER(country) IN ('CZECH REPUBLIC', 'CZECHIA')
),
wage_yoy_overall AS (
  SELECT
    year,
    ROUND(
      CAST(
        (value / NULLIF(LAG(value) OVER (ORDER BY year), 0) - 1) * 100
        AS NUMERIC
      ), 2
    ) AS wage_yoy
  FROM "t_Jana_Adamova_project_SQL_primary_final"
  WHERE subject = 'wage' AND level = 'overall'
),
price_yoy_overall AS (
  SELECT
    year,
    ROUND(
      CAST(
        (value / NULLIF(LAG(value) OVER (ORDER BY year), 0) - 1) * 100
        AS NUMERIC
      ), 2
    ) AS price_yoy
  FROM "t_Jana_Adamova_project_SQL_primary_final"
  WHERE subject = 'price' AND level = 'overall'
),
lagged_join AS (
  SELECT
    g.year,
    LAG(g.gdp_yoy) OVER (ORDER BY g.year) AS gdp_yoy_prev_year,
    w.wage_yoy,
    p.price_yoy
  FROM gdp_cz_yoy g
  LEFT JOIN wage_yoy_overall  w ON w.year = g.year
  LEFT JOIN price_yoy_overall p ON p.year = g.year
)
SELECT
  year,
  ROUND(gdp_yoy_prev_year::NUMERIC, 2) AS gdp_yoy_prev_year,
  wage_yoy  AS wage_yoy_pct,
  price_yoy AS price_yoy_pct
FROM lagged_join
WHERE gdp_yoy_prev_year IS NOT NULL
ORDER BY year;

-- Rozšíření o evropské země
-- Všechny evropské země - HDP per capita YoY (stejný rok)
WITH gdp_europe AS (
  SELECT
    country,
    year,
    ROUND(CAST(gdp_per_capita AS NUMERIC), 2) AS gdp_pc,
    ROUND(
      CAST(
        (gdp_per_capita / NULLIF(LAG(gdp_per_capita) OVER (PARTITION BY country ORDER BY year), 0) - 1) * 100
        AS NUMERIC
      ), 2
    ) AS gdp_yoy
  FROM "t_Jana_Adamova_project_SQL_secondary_final"
  WHERE year BETWEEN 2006 AND 2018
)
SELECT
  country,
  year,
  gdp_pc,
  gdp_yoy
FROM gdp_europe
WHERE gdp_yoy IS NOT NULL
ORDER BY country, year;

-- Všechny evropské země - HDP YoY s ročním zpožděním (lag-1)
WITH gdp_europe_yoy AS (
  SELECT
    country,
    year,
    ROUND(
      CAST(
        (gdp_per_capita / NULLIF(LAG(gdp_per_capita) OVER (PARTITION BY country ORDER BY year), 0) - 1) * 100
        AS NUMERIC
      ), 2
    ) AS gdp_yoy
  FROM "t_Jana_Adamova_project_SQL_secondary_final"
  WHERE year BETWEEN 2006 AND 2018
),
gdp_europe_lagged AS (
  SELECT
    country,
    year,
    LAG(gdp_yoy) OVER (PARTITION BY country ORDER BY year) AS gdp_yoy_prev_year
  FROM gdp_europe_yoy
)
SELECT
  country,
  year,
  ROUND(gdp_yoy_prev_year::NUMERIC, 2) AS gdp_yoy_prev_year
FROM gdp_europe_lagged
WHERE gdp_yoy_prev_year IS NOT NULL
ORDER BY country, year;

-- Evropský průměr, min, max HDP YoY za každý rok
WITH gdp_yoy_per_country AS (
  SELECT
    country,
    year,
    ROUND(
      CAST(
        (gdp_per_capita / NULLIF(LAG(gdp_per_capita) OVER (PARTITION BY country ORDER BY year), 0) - 1) * 100
        AS NUMERIC
      ), 2
    ) AS gdp_yoy
  FROM "t_Jana_Adamova_project_SQL_secondary_final"
  WHERE year BETWEEN 2006 AND 2018
)
SELECT
  year,
  ROUND(AVG(gdp_yoy), 2) AS avg_gdp_yoy_europe,
  ROUND(MIN(gdp_yoy), 2) AS min_gdp_yoy,
  ROUND(MAX(gdp_yoy), 2) AS max_gdp_yoy,
  COUNT(*)               AS countries_reporting
FROM gdp_yoy_per_country
WHERE gdp_yoy IS NOT NULL
GROUP BY year
ORDER BY year;
