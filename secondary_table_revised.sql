DROP TABLE IF EXISTS "t_Jana_Adamova_project_SQL_secondary_final";
DROP TABLE IF EXISTS tmp_europe_countries;

-- 1) Výběr evropských zemí z countries (včetně ČR)
CREATE TEMP TABLE tmp_europe_countries AS
SELECT
  TRIM(country::TEXT)         AS country,
  TRIM(region_in_world::TEXT) AS region_in_world
FROM countries
WHERE COALESCE(region_in_world, '') ILIKE '%europe%';


-- 2) Vytvoření finální tabulky
CREATE TABLE "t_Jana_Adamova_project_SQL_secondary_final" (
  country        TEXT        NOT NULL,
  year           INT         NOT NULL,
  gdp            NUMERIC(18,2),
  population     NUMERIC(18,2),
  gdp_per_capita NUMERIC(18,2),
  gini           NUMERIC(10,2),
  gdp_yoy        NUMERIC(10,2),
  population_yoy NUMERIC(10,2)
);


-- 3) Naplnění tabulky daty z economies (2006–2018, pouze evropské státy)
WITH eco AS (
  SELECT
    -- Sjednocení názvů zemí kvůli odchylkám (Czechia vs. Czech Republic apod.)
    CASE
      WHEN UPPER(TRIM(country)) IN ('CZECHIA', 'CZECH REPUBLIC') THEN 'Czech Republic'
      ELSE TRIM(country)
    END                          AS country_norm,
    year::INT                    AS year,
    gdp::DOUBLE PRECISION        AS gdp,
    population::DOUBLE PRECISION AS population,
    gini::DOUBLE PRECISION       AS gini
  FROM economies
  WHERE year BETWEEN 2006 AND 2018
    AND country IS NOT NULL
)
INSERT INTO "t_Jana_Adamova_project_SQL_secondary_final"
  (country, year, gdp, population, gdp_per_capita, gini, gdp_yoy, population_yoy)
SELECT
  e.country_norm                                                   AS country,
  e.year                                                           AS year,
  ROUND(CAST(e.gdp AS NUMERIC), 2)                                 AS gdp,
  ROUND(CAST(e.population AS NUMERIC), 2)                          AS population,
  ROUND(CAST(e.gdp / NULLIF(e.population, 0) AS NUMERIC), 2)       AS gdp_per_capita,
  CASE
    WHEN e.gini IS NOT NULL THEN ROUND(CAST(e.gini AS NUMERIC), 2)
  END                                                              AS gini,
  ROUND(
    CAST(
      (e.gdp / NULLIF(LAG(e.gdp) OVER (PARTITION BY e.country_norm ORDER BY e.year), 0) - 1) * 100
      AS NUMERIC
    ), 2
  )                                                                AS gdp_yoy,
  ROUND(
    CAST(
      (e.population / NULLIF(LAG(e.population) OVER (PARTITION BY e.country_norm ORDER BY e.year), 0) - 1) * 100
      AS NUMERIC
    ), 2
  )                                                                AS population_yoy
FROM eco e
JOIN tmp_europe_countries eu
  ON UPPER(TRIM(e.country_norm)) = UPPER(TRIM(eu.country));


-- Kontrola základních počtů a rozsahu let
SELECT
  COUNT(*)              AS rows_total,
  COUNT(DISTINCT country) AS countries_total,
  MIN(year)             AS min_year,
  MAX(year)             AS max_year
FROM "t_Jana_Adamova_project_SQL_secondary_final";


-- Kontrola výskytu hodnot NULL
SELECT
  SUM(CASE WHEN gdp IS NULL THEN 1 ELSE 0 END)            AS null_gdp,
  SUM(CASE WHEN population IS NULL THEN 1 ELSE 0 END)     AS null_population,
  SUM(CASE WHEN gdp_per_capita IS NULL THEN 1 ELSE 0 END) AS null_gdp_pc,
  SUM(CASE WHEN gini IS NULL THEN 1 ELSE 0 END)           AS null_gini
FROM "t_Jana_Adamova_project_SQL_secondary_final";


-- Kde chybí HDP (přehled podle země a roku)
SELECT
  country,
  COUNT(*) AS null_gdp_rows
FROM "t_Jana_Adamova_project_SQL_secondary_final"
WHERE gdp IS NULL
GROUP BY country
ORDER BY null_gdp_rows DESC, country;


-- Kontrola úplnosti dat pro Českou republiku (klíčové pro Q5)
SELECT
  year,
  gdp,
  gdp_per_capita,
  gini
FROM "t_Jana_Adamova_project_SQL_secondary_final"
WHERE UPPER(country) IN ('CZECH REPUBLIC', 'CZECHIA')
ORDER BY year;










