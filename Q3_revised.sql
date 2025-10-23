WITH prices_by_category AS (
  SELECT
    year,
    code             AS category_code,
    name             AS category_name,
    value 			 AS avg_price
  FROM "t_Jana_Adamova_project_SQL_primary_final"
  WHERE subject = 'price'
    AND level   = 'category'
),
price_yoy_per_category AS (
  SELECT
    category_code,
    category_name,
    year,
    (avg_price / LAG(avg_price) OVER (
       PARTITION BY category_code ORDER BY year
     ) - 1) * 100.0 AS yoy_pct
  FROM prices_by_category
)
SELECT
  category_code                               AS category,
  MAX(category_name)                          AS category_name,
  ROUND(AVG(yoy_pct)::numeric, 2)             AS avg_yoy_pct
FROM price_yoy_per_category
WHERE yoy_pct IS NOT NULL
GROUP BY category_code
ORDER BY avg_yoy_pct ASC
LIMIT 10;  -- TOP 10 nejpomaleji zdražujících kategorií

--Pozn.: První rok má NULL (není s čím srovnat), proto je v průměru vynechán.