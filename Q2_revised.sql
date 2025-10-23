WITH wages_overall AS (
  SELECT year, value AS wage
  FROM "t_Jana_Adamova_project_SQL_primary_final"
  WHERE subject = 'wage' AND level = 'overall'
),
milk_price AS (
  SELECT year, value AS milk_price
  FROM "t_Jana_Adamova_project_SQL_primary_final"
  WHERE subject = 'price' AND level = 'category' AND TRIM(code) = '114201'  -- mléko 1 l
),
bread_price AS (
  SELECT year, value AS bread_price
  FROM "t_Jana_Adamova_project_SQL_primary_final"
  WHERE subject = 'price' AND level = 'category' AND TRIM(code) = '111301'  -- chléb 1 kg
),
combined AS (
  SELECT
    w.year,
    w.wage,
    m.milk_price,
    b.bread_price
  FROM wages_overall w
  JOIN milk_price  m ON m.year = w.year
  JOIN bread_price b ON b.year = w.year
),
year_bounds AS (
  SELECT MIN(year) AS first_year, MAX(year) AS last_year
  FROM "t_Jana_Adamova_project_SQL_primary_final"
  WHERE subject = 'wage' AND level = 'overall'
)
SELECT 
  CASE WHEN c.year = yb.first_year THEN 'first' ELSE 'last' END AS which_year,
  c.year,
  ROUND(c.wage, 2)        AS avg_gross_wage_czk_per_month,
  ROUND(c.milk_price, 2)  AS milk_price_czk_per_l,
  ROUND(c.bread_price, 2) AS bread_price_czk_per_kg,
  ROUND(c.wage / NULLIF(c.milk_price, 0), 1)  AS liters_of_milk,
  ROUND(c.wage / NULLIF(c.bread_price, 0), 1) AS kg_of_bread
FROM combined c
CROSS JOIN year_bounds yb
WHERE c.year IN (yb.first_year, yb.last_year)
ORDER BY c.year;