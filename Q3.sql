WITH cp AS (
  SELECT year, code AS category, name AS category_name, value AS avg_price
  FROM "t_Jana_Adamova_project_SQL_primary_final"
  WHERE subject='price' AND level='category'
),
yoy AS (
  SELECT
    category,
    category_name,
    year,
    (avg_price / LAG(avg_price) OVER (PARTITION BY category ORDER BY year) - 1) * 100 AS yoy_pct
  FROM cp
)
SELECT
  category,
  MAX(category_name) AS category_name,
  ROUND(AVG(yoy_pct)::numeric, 2) AS avg_yoy_pct
FROM yoy
WHERE yoy_pct IS NOT NULL
GROUP BY category
ORDER BY avg_yoy_pct ASC
LIMIT 10;   -- TOP 10 nejpomaleji zdražujících kategorií

--Pozn.: První rok má NULL (není s čím srovnat), proto je v průměru vynechán.