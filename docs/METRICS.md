# Metrics and comparison periods

Use these definitions for the food delivery case study's SQL, notebook, and reports. The [data dictionary](DATA_DICTIONARY.md) describes the source fields and the limits of order-to-complaint matching.

## Reporting windows

| Question | Dates to include (inclusive) | Reporting label |
|---|---|---|
| What happened across the extract? | October 1 through December 29, 2025 | Full observed period, 90 days |
| What was recorded in each calendar month? | October 1–31, November 1–30, December 1–29 | Monthly actuals, with December labelled partial |
| How did performance change across months? | Days 1–29 of October, November, and December 2025 | Comparable 29-day periods |

Use the comparable windows for growth, revenue decomposition, and month-to-month city or channel comparisons. For the headline change, use October as the baseline and December as the comparison. Equal duration controls for the number of observed days. Weekday and holiday composition can still differ.

Group order activity by year and month of `order_date`. Use `complaint_date` for complaint filing volume and `signup_date` for registrations. Compute percentage change as `100 × (later − earlier) / earlier`. Report differences between percentage rates in percentage points. Use unrounded amounts for calculations, round only the reported result, and report a ratio with a zero denominator as unavailable.

## Order activity and revenue

Count source order rows before joining complaints. Join restaurant commission by `restaurant_id` and acquisition channel by `user_id`, with one matching profile per order. Use `orders.city` for order geography. Apply the selected dates and segment to both sides of every ratio.

| Metric | Definition |
|---|---|
| Order records | Count all rows, including cancellations and negative values. A repeated order ID can identify multiple source rows. |
| Completed orders | Count rows with `is_cancelled = 0`, including those with negative order values. |
| Eligible completed orders | Count rows with `is_cancelled = 0` and `order_value >= 0`. This is the population for all monetary metrics below. |
| Cancellation rate | 100 × rows with `is_cancelled = 1` / all order records. |
| Active ordering users | Count distinct `user_id` across all order records in the window. For a 29-day comparison, label this “active ordering users, days 1–29.” This measures observed ordering activity, including attempts later cancelled. |

| Monetary metric | Calculation on eligible completed orders |
|---|---|
| Gross order value (GOV, also called GMV in this project) | Sum of `order_value`, in ₹. |
| Average order value (AOV) | GOV / eligible completed orders. |
| Commission revenue | Sum of `order_value × commission_percentage / 100` calculated for each order using its restaurant's rate. |
| Delivery fee revenue | Sum of `delivery_fee`. |
| Total discounts | Sum of `discount_applied`, expressed as a positive expense. |
| Average discount per order | Total discounts / eligible completed orders, in ₹. |
| Discount intensity | 100 × total discounts / GOV. |
| Net revenue | Commission revenue + delivery fee revenue − total discounts, in ₹. |
| Net revenue as a share of GOV | 100 × net revenue / GOV. Operating costs are unavailable, so profitability cannot be inferred from this ratio. |

The calculation assumes the platform funds the entire recorded discount. The files provide no split by funder. Cancelled and negative-value records contribute zero to the reported revenue totals. For the accounting breakdown, the change in commission plus the change in fees minus the change in discounts must equal the change in net revenue.

## Complaints, acquisition, and cohorts

| Metric | Population and calculation |
|---|---|
| Complaints filed | Count distinct `complaint_id` by filing date, including unmatched and ambiguous references. |
| Complaints filed per 100 order records | 100 × complaints filed during the window / order records placed during the same window. The two counts use different event dates and can include different orders. |
| Orders with an attributable complaint (%) | Resolve matches against the entire orders file first. Within the order-date window, count rows with at least one uniquely matched complaint anywhere in the supplied complaints file. Divide by all order records in the same window and segment, then multiply by 100. Report ambiguous and unmatched complaint counts separately. Later orders have less time to receive a complaint before the extract ends. |
| Delivery time and complaints | Average recorded delivery minutes among completed orders with a populated duration. For complaint rates by duration, use the attributable rate above restricted to completed orders in each band. Report missing times separately with their count. |
| Registered users by channel | Count distinct users in each acquisition channel with signup on or before the window end, including users with zero orders. For new registrations, restrict signup to the window itself. |
| Revenue per registered user by channel | Sum eligible order revenue in the window for the channel's registered users on or after their individual signup dates. Divide by the registered users in that channel as of window end. Report excluded pre-signup revenue separately to reconcile with platform totals. Acquisition spend is unavailable for calculating ROI. |
| Three-month signup cohort revenue | Group users by signup year-month and channel. For each user, sum eligible revenue from signup inclusive to signup plus three calendar months exclusive. Require order coverage for the entire interval before comparing cohorts. For revenue per cohort user, divide by the cohort's distinct users, including zero-order users. |

The order extract is too short to observe a complete three-calendar-month post-signup interval for any user. Report the three-month KPI as unavailable for this extract. A shorter cohort comparison must label its horizon and include only users whose entire observation window is covered.

## Reference totals

These values were calculated from the source CSVs. The full-period row includes October 30–31 and November 30. Distinct users are counted separately within each window.

| Window (2025) | Order records | Completed | Eligible completed | Active ordering users | Cancellation rate | GOV (₹) | AOV (₹) | Net revenue (₹) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| October 1–29 | 80,896 | 71,163 | 70,560 | 25,868 | 12.03% | 44,006,407.33 | 623.67 | 2,896,746.81 |
| November 1–29 | 79,832 | 70,432 | 69,873 | 25,777 | 11.77% | 41,917,884.25 | 599.92 | 2,501,805.37 |
| December 1–29 | 80,929 | 71,091 | 70,539 | 25,857 | 12.16% | 41,705,314.84 | 591.24 | 2,176,770.91 |
| Full observed period | 250,000 | 220,017 | 218,257 | 27,248 | 11.99% | 132,129,714.27 | 605.39 | 7,861,093.19 |
