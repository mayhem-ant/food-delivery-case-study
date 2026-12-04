-- SQLite 3.46+. Run after load_data.sql. Monetary outputs are in rupees.
DROP TABLE IF EXISTS temp.complaint_matches;
DROP TABLE IF EXISTS temp.order_facts;
DROP VIEW IF EXISTS temp.reporting_windows;
DROP VIEW IF EXISTS temp.restaurant_ranks;

-- Resolve references before any period or city filter. Keep every filing.
CREATE TEMP TABLE complaint_matches AS
WITH occurrences AS (
    SELECT order_id, COUNT(*) AS matches FROM orders GROUP BY order_id
)
SELECT c.*, COALESCE(o.matches, 0) AS matches
FROM complaints c LEFT JOIN occurrences o USING (order_id);

CREATE TEMP TABLE order_facts AS
WITH attributed AS (
    SELECT DISTINCT order_id FROM complaint_matches WHERE matches = 1
), amounts AS (
    SELECT o.*, u.signup_date, u.acquisition_channel, r.commission_percentage,
           a.order_id IS NOT NULL AS has_complaint,
           CASE WHEN is_cancelled = 0 AND order_value >= 0 THEN order_value END AS gov
    FROM orders o
    JOIN users u USING (user_id)
    JOIN restaurants r USING (restaurant_id)
    LEFT JOIN attributed a USING (order_id)
)
SELECT amounts.*, gov * commission_percentage / 100.0 AS commission,
       CASE WHEN gov IS NOT NULL THEN delivery_fee END AS fee,
       CASE WHEN gov IS NOT NULL THEN discount_applied END AS discount,
       gov * commission_percentage / 100.0 + delivery_fee - discount_applied AS net
FROM amounts;
CREATE INDEX temp.facts_by_user_date ON order_facts(user_id, order_date);

CREATE TEMP VIEW reporting_windows AS
SELECT 'monthly actuals' AS period, substr(order_date, 1, 7) AS month, f.*
FROM order_facts f
UNION ALL
SELECT 'days 1-29', substr(order_date, 1, 7), f.*
FROM order_facts f WHERE substr(order_date, 9, 2) <= '29'
UNION ALL
SELECT 'full extract', 'all', f.* FROM order_facts f;

-- Platform results. Monthly actuals cover 31, 30 and 29 days respectively.
SELECT period, month, COUNT(DISTINCT order_date) AS observed_days,
       COUNT(*) AS order_records, SUM(1-is_cancelled) AS completed_orders,
       COUNT(gov) AS eligible_completed, COUNT(DISTINCT user_id) AS active_ordering_users,
       ROUND(100.0 * AVG(is_cancelled), 2) AS cancellation_pct,
       ROUND(SUM(gov), 2) AS gov_rupees, ROUND(AVG(gov), 2) AS aov,
       ROUND(SUM(commission), 2) AS commission_rupees, ROUND(SUM(fee), 2) AS delivery_fees,
       ROUND(SUM(discount), 2) AS discounts, ROUND(AVG(discount), 2) AS avg_discount,
       ROUND(100.0 * SUM(discount) / NULLIF(SUM(gov), 0), 2) AS discount_intensity_pct,
       ROUND(SUM(net), 2) AS net_revenue,
       ROUND(100.0 * SUM(net) / NULLIF(SUM(gov), 0), 2) AS net_share_of_gov_pct
FROM reporting_windows GROUP BY period, month ORDER BY period, month;

-- City results. The complaint numerator counts only uniquely attributable orders.
SELECT period, month, city, COUNT(*) AS order_records, COUNT(gov) AS eligible_completed,
       ROUND(AVG(gov), 2) AS aov, ROUND(SUM(net), 2) AS net_revenue,
       ROUND(100.0 * AVG(is_cancelled), 2) AS cancellation_pct,
       SUM(has_complaint) AS attributed_orders,
       ROUND(100.0 * AVG(has_complaint), 2) AS attributed_complaint_pct
FROM reporting_windows GROUP BY period, month, city ORDER BY period, month, city;

-- Full-period acquisition results include registered users with zero orders.
WITH by_user AS (
    SELECT user_id, COUNT(gov) AS eligible_orders,
           SUM(CASE WHEN order_date >= signup_date THEN net END) AS post_signup_net,
           SUM(CASE WHEN order_date < signup_date THEN net END) AS pre_signup_net,
           SUM(discount) AS discounts
    FROM order_facts GROUP BY user_id
)
SELECT u.acquisition_channel, COUNT(*) AS registered_users,
       SUM(COALESCE(b.eligible_orders, 0)) AS eligible_orders,
       ROUND(SUM(COALESCE(b.post_signup_net, 0)), 2) AS post_signup_net,
       ROUND(SUM(COALESCE(b.pre_signup_net, 0)), 2) AS excluded_pre_signup_net,
       ROUND(AVG(COALESCE(b.post_signup_net, 0)), 2) AS revenue_per_registered_user,
       ROUND(SUM(b.discounts) / NULLIF(SUM(b.eligible_orders), 0), 2) AS avg_discount_per_eligible_order
FROM users u LEFT JOIN by_user b USING (user_id)
WHERE u.signup_date <= (SELECT MAX(order_date) FROM orders)
GROUP BY u.acquisition_channel ORDER BY u.acquisition_channel;

-- A signup cohort is comparable only when all members have three months of coverage.
WITH coverage AS (
    SELECT MIN(order_date) AS first_day, date(MAX(order_date), '+1 day') AS end_exclusive FROM orders
), members AS (
    SELECT u.*, date(signup_date, '+3 months', 'floor') AS end_date,
           signup_date >= first_day AND date(signup_date, '+3 months', 'floor') <= end_exclusive AS covered
    FROM users u CROSS JOIN coverage
), member_revenue AS (
    SELECT m.user_id, substr(m.signup_date, 1, 7) AS cohort_month,
           m.acquisition_channel, m.covered, COALESCE(SUM(f.net), 0) AS revenue
    FROM members m LEFT JOIN order_facts f
      ON m.covered AND f.user_id = m.user_id
     AND f.order_date >= m.signup_date AND f.order_date < m.end_date
    GROUP BY m.user_id, cohort_month, m.acquisition_channel, m.covered
)
SELECT cohort_month, acquisition_channel, COUNT(*) AS cohort_users, SUM(covered) AS fully_observed_users,
       CASE WHEN MIN(covered) THEN ROUND(SUM(revenue), 2) END AS three_month_net,
       CASE WHEN MIN(covered) THEN ROUND(AVG(revenue), 2) END AS three_month_net_per_user
FROM member_revenue GROUP BY cohort_month, acquisition_channel ORDER BY cohort_month, acquisition_channel;

-- Restaurant benchmarking retains the original minimum of 11 order records.
-- Percentile cutoffs include ties. Segment sizes can therefore exceed 10%.
CREATE TEMP VIEW restaurant_ranks AS
WITH rates AS (
    SELECT restaurant_id, commission_percentage, COUNT(*) AS order_records,
           AVG(has_complaint) AS complaint_rate, AVG(is_cancelled) AS cancellation_rate
    FROM order_facts GROUP BY restaurant_id, commission_percentage HAVING COUNT(*) > 10
), metrics AS (
    SELECT restaurant_id, commission_percentage, order_records, 'complaint' AS metric, complaint_rate AS rate FROM rates
    UNION ALL
    SELECT restaurant_id, commission_percentage, order_records, 'cancellation', cancellation_rate FROM rates
)
SELECT *, PERCENT_RANK() OVER (PARTITION BY metric ORDER BY rate DESC) AS worst_rank,
          PERCENT_RANK() OVER (PARTITION BY metric ORDER BY rate ASC) AS best_rank
FROM metrics;

SELECT metric, restaurant_id, order_records, ROUND(100 * rate, 2) AS rate_pct, commission_percentage
FROM restaurant_ranks WHERE worst_rank <= 0.10 ORDER BY metric, rate DESC, restaurant_id;

WITH segments AS (
    SELECT metric, 'highest rates' AS segment, commission_percentage FROM restaurant_ranks WHERE worst_rank <= 0.10
    UNION ALL
    SELECT metric, 'lowest rates', commission_percentage FROM restaurant_ranks WHERE best_rank <= 0.10
)
SELECT metric, segment, COUNT(*) AS restaurants, ROUND(AVG(commission_percentage), 2) AS avg_commission_pct
FROM segments GROUP BY metric, segment ORDER BY metric, segment;

-- Full-extract quality controls. The first query identifies each repeated ID.
SELECT order_id, COUNT(*) AS occurrences FROM orders GROUP BY order_id HAVING COUNT(*) > 1 ORDER BY order_id;
SELECT COUNT(*) - COUNT(DISTINCT order_id) AS excess_id_occurrences FROM orders;
SELECT is_cancelled, SUM(order_value < 0) AS negative_values,
       ROUND(SUM(CASE WHEN order_value < 0 THEN order_value END), 2) AS negative_total,
       SUM(delivery_time_minutes IS NULL) AS missing_delivery_times
FROM orders GROUP BY is_cancelled ORDER BY is_cancelled;
SELECT COUNT(*) AS pre_signup_records, COUNT(gov) AS pre_signup_eligible,
       ROUND(SUM(net), 2) AS pre_signup_net FROM order_facts WHERE order_date < signup_date;
SELECT CASE matches WHEN 0 THEN 'unmatched' WHEN 1 THEN 'unique' ELSE 'ambiguous' END AS attribution,
       COUNT(*) AS complaints FROM complaint_matches GROUP BY attribution ORDER BY attribution;
