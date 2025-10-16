WITH w AS (
  SELECT year, value AS wage
  FROM "t_Jana_Adamova_project_SQL_primary_final"
  WHERE subject='wage' AND level='overall'
),
p AS (
  SELECT year, value AS food
  FROM "t_Jana_Adamova_project_SQL_primary_final"
  WHERE subject='price' AND level='overall'
),
wy AS (
  SELECT year, (wage / LAG(wage) OVER (ORDER BY year) - 1) * 100 AS wage_yoy
  FROM w
),
py AS (
  SELECT year, (food / LAG(food) OVER (ORDER BY year) - 1) * 100 AS price_yoy
  FROM p
)
SELECT 
  py.year,
  ROUND(py.price_yoy::numeric,2) AS price_yoy_pct,
  ROUND(wy.wage_yoy::numeric,2)  AS wage_yoy_pct,
  ROUND((py.price_yoy - wy.wage_yoy)::numeric,2) AS diff_pp
FROM py
LEFT JOIN wy USING(year)
WHERE py.price_yoy - wy.wage_yoy > 10
ORDER BY py.year;

-- Top rozdíly (ceny − mzdy), sestupně
WITH w AS (
  SELECT year, value AS wage
  FROM "t_Jana_Adamova_project_SQL_primary_final"
  WHERE subject='wage' AND level='overall'
),
p AS (
  SELECT year, value AS food
  FROM "t_Jana_Adamova_project_SQL_primary_final"
  WHERE subject='price' AND level='overall'
),
wy AS (
  SELECT year, (wage / LAG(wage) OVER (ORDER BY year) - 1) * 100 AS wage_yoy
  FROM w
),
py AS (
  SELECT year, (food / LAG(food) OVER (ORDER BY year) - 1) * 100 AS price_yoy
  FROM p
)
SELECT 
  py.year,
  ROUND(py.price_yoy::numeric,2) AS price_yoy_pct,
  ROUND(wy.wage_yoy::numeric,2)  AS wage_yoy_pct,
  ROUND((py.price_yoy - wy.wage_yoy)::numeric,2) AS diff_pp
FROM py
LEFT JOIN wy USING(year)
WHERE py.price_yoy IS NOT NULL AND wy.wage_yoy IS NOT NULL
ORDER BY diff_pp DESC
LIMIT 10;	