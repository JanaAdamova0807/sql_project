WITH w AS (
  SELECT year, value AS wage
  FROM "t_Jana_Adamova_project_SQL_primary_final"
  WHERE subject='wage' AND level='overall'
),
milk AS (
  SELECT year, value AS milk_price
  FROM "t_Jana_Adamova_project_SQL_primary_final"
  WHERE subject='price' AND level='category' AND code='114201' -- mléko 1 l
),
bread AS (
  SELECT year, value AS bread_price
  FROM "t_Jana_Adamova_project_SQL_primary_final"
  WHERE subject='price' AND level='category' AND code='111301' -- chléb 1 kg
),
y AS (
  SELECT w.year, w.wage, milk.milk_price, bread.bread_price
  FROM w JOIN milk USING(year) JOIN bread USING(year)
),
bounds AS (
  SELECT MIN(year) AS first_year, MAX(year) AS last_year FROM y
)
SELECT 
  CASE WHEN y.year=bounds.first_year THEN 'first' ELSE 'last' END AS which_year,
  y.year,
  ROUND(y.wage,2) AS avg_gross_wage_czk_per_month,
  ROUND(y.milk_price,2) AS milk_price_czk_per_l,
  ROUND(y.bread_price,2) AS bread_price_czk_per_kg,
  ROUND(y.wage/NULLIF(y.milk_price,0),1)  AS liters_of_milk,
  ROUND(y.wage/NULLIF(y.bread_price,0),1) AS kg_of_bread
FROM y, bounds
WHERE y.year IN (bounds.first_year, bounds.last_year)
ORDER BY y.year;