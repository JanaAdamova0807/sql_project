WITH wages_overall AS (
  SELECT year, value::numeric AS wage
  FROM "t_Jana_Adamova_project_SQL_primary_final"
  WHERE subject = 'wage' AND level = 'overall'
),
prices_overall AS (
  SELECT year, value::numeric AS food
  FROM "t_Jana_Adamova_project_SQL_primary_final"
  WHERE subject = 'price' AND level = 'overall'
),
wage_yoy_overall AS (
  SELECT year,
         (wage / LAG(wage) OVER (ORDER BY year) - 1) * 100.0 AS wage_yoy
  FROM wages_overall
),
price_yoy_overall AS (
  SELECT year,
         (food / LAG(food) OVER (ORDER BY year) - 1) * 100.0 AS price_yoy
  FROM prices_overall
)
SELECT 
  pyo.year,
  ROUND(pyo.price_yoy::numeric, 2) AS price_yoy_pct,
  ROUND(wyo.wage_yoy::numeric, 2)  AS wage_yoy_pct,
  ROUND((pyo.price_yoy - wyo.wage_yoy)::numeric, 2) AS diff_pp
FROM price_yoy_overall pyo
JOIN wage_yoy_overall  wyo ON wyo.year = pyo.year
WHERE (pyo.price_yoy - wyo.wage_yoy) > 10
ORDER BY pyo.year;

-- Top rozdíly (ceny − mzdy), sestupně
WITH wages_overall AS (
  SELECT year, value::numeric AS wage
  FROM "t_Jana_Adamova_project_SQL_primary_final"
  WHERE subject = 'wage' AND level = 'overall'
),
prices_overall AS (
  SELECT year, value::numeric AS food
  FROM "t_Jana_Adamova_project_SQL_primary_final"
  WHERE subject = 'price' AND level = 'overall'
),
wage_yoy_overall AS (
  SELECT year,
         (wage / LAG(wage) OVER (ORDER BY year) - 1) * 100.0 AS wage_yoy
  FROM wages_overall
),
price_yoy_overall AS (
  SELECT year,
         (food / LAG(food) OVER (ORDER BY year) - 1) * 100.0 AS price_yoy
  FROM prices_overall
)
SELECT 
  pyo.year,
  ROUND(pyo.price_yoy::numeric, 2) AS price_yoy_pct,
  ROUND(wyo.wage_yoy::numeric, 2)  AS wage_yoy_pct,
  ROUND((pyo.price_yoy - wyo.wage_yoy)::numeric, 2) AS diff_pp
FROM price_yoy_overall pyo
JOIN wage_yoy_overall  wyo ON wyo.year = pyo.year
WHERE pyo.price_yoy IS NOT NULL AND wyo.wage_yoy IS NOT NULL
ORDER BY diff_pp DESC
LIMIT 10;
