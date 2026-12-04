# Food delivery data dictionary

The four CSV files contain 250,000 order records across 10 Indian cities. Orders cover 90 consecutive days, from October 1 through December 29, 2025. December therefore contains 29 observed days. Counts and ranges below describe the supplied files.

| File | Rows | What one row represents | Date coverage (inclusive) |
|---|---:|---|---|
| [orders.csv](../data/orders.csv) | 250,000 | An order record | 2025-10-01 to 2025-12-29 |
| [users.csv](../data/users.csv) | 30,000 | A registered user | Signups from 2025-08-01 to 2025-12-28 |
| [restaurants.csv](../data/restaurants.csv) | 10,000 | A restaurant | Onboardings from 2024-01-01 to 2025-05-14 |
| [complaints.csv](../data/complaints.csv) | 18,564 | A complaint | Filings from 2025-10-01 to 2025-12-29 |

Dates use `YYYY-MM-DD`. Read identifiers as text to preserve prefixes and leading zeros. Monetary amounts are in Indian rupees (₹). The three city fields use the same ten labels and describe different entities: Ahmedabad, Bangalore, Chennai, Delhi, Hyderabad, Jaipur, Kolkata, Lucknow, Mumbai, and Pune.

For KPI formulas and reporting windows, see [Metrics and comparison periods](METRICS.md).

## orders.csv

| Column | Type | Meaning and observed values |
|---|---|---|
| `order_id` | Text | Recorded order identifier. There are 248,508 distinct values. See the join notes below. |
| `user_id` | Text | User associated with the order. Matches `users.user_id`. |
| `restaurant_id` | Text | Restaurant associated with the order. Matches `restaurants.restaurant_id`. |
| `order_date` | Date | Date the order was placed. |
| `order_value` | Decimal | Recorded order amount in ₹. Includes 2,000 negative values. |
| `discount_applied` | Decimal | Discount amount in ₹. The file gives a single amount per record without a funding breakdown. |
| `delivery_fee` | Integer | Recorded delivery fee in ₹. Observed values are 20, 30, and 40. |
| `delivery_time_minutes` | Decimal | Recorded delivery duration in minutes. Populated values range from 15 to 90. |
| `is_cancelled` | Integer flag | 1 for cancelled, 0 for non-cancelled. |
| `payment_type` | Text | Payment method: Card, COD, UPI. |
| `city` | Text | City recorded on the order. Use this field when grouping by order city. |

## users.csv

| Column | Type | Meaning and observed values |
|---|---|---|
| `user_id` | Text | Unique user identifier. |
| `signup_date` | Date | Recorded registration date. |
| `city` | Text | City on the user profile. |
| `acquisition_channel` | Text | Recorded channel: Affiliate, Google, Influencer, Instagram, Meta Ads, Referral, Unknown, Youtube Ads. `Unknown` is a literal category. |
| `is_premium` | Integer flag | Premium status. 1 indicates premium and 0 indicates non-premium. |

## restaurants.csv

| Column | Type | Meaning and observed values |
|---|---|---|
| `restaurant_id` | Text | Unique restaurant identifier. |
| `city` | Text | City on the restaurant record. |
| `cuisine` | Text | Cuisine category: Biryani, Chinese, Fast Food, Indian, Italian, Multi Cuisine, Thai. |
| `avg_rating` | Decimal | Recorded average restaurant rating. Observed values range from 2.8 to 4.8. |
| `onboarding_date` | Date | Date the restaurant joined the platform. |
| `commission_percentage` | Integer | Restaurant commission in percentage points, from 15 to 27. A value of 18 represents 18%. |

## complaints.csv

| Column | Type | Meaning and observed values |
|---|---|---|
| `order_id` | Text | Referenced order identifier. Each value appears once in the complaints file. |
| `complaint_id` | Text | Unique complaint identifier. |
| `complaint_type` | Text | Recorded category: App Issue, Food Quality, Late Delivery, Missing Item, Payment Failure, Refund Not Processed, Wrong Item. |
| `complaint_date` | Date | Date the complaint was filed. |
| `resolution_time_hours` | Integer | Recorded time to resolution in hours, from 4 to 47. |

## Join coverage and data quality

- **User and restaurant joins.** Every order row matches exactly one user and one restaurant. Across those user matches, 73,316 order rows have an order date earlier than the user's recorded signup date. This affects signup-based cohort analysis.
- **Repeated order IDs.** 1,484 IDs appear twice and four appear three times, giving 1,492 occurrences beyond the first. There are zero exact duplicate rows and zero repeated `(order_id, user_id)` pairs. Complaints contain only `order_id` for linking to an order.
- **Complaint attribution.** Of the 18,564 complaints, 18,354 match one order row, 118 match two rows each, and 92 have no matching order row. An inner join on `order_id` produces 18,590 rows. Only the 18,354 single matches identify an order row unambiguously.
- **Negative amounts.** Of the 2,000 negative order values, 1,760 occur on non-cancelled records and 240 on cancelled records. The files provide no reason code for these amounts.
- **Missing values.** The only field with missing values is `orders.delivery_time_minutes`. Of its 1,500 missing values, 1,321 occur on non-cancelled records and 179 on cancelled records.

## How to handle flagged records

Preserve the four source CSVs. Derive the following flags on the full extract before filtering by month, city, or restaurant. A row can have several flags. The four order flags below cover 77,950 distinct rows in total. Apply each rule only to the metrics it affects.

| Order flag | Condition and affected rows | Treatment |
|---|---|---|
| Repeated order ID | The ID occurs on more than one source row. Flag all 2,980 rows sharing the 1,488 repeated IDs. | Retain each source row once for order, cancellation, and revenue calculations, subject to the usual revenue eligibility rule. Retaining only the first row per ID would discard records for different users. Resolve complaints separately as described below. |
| Negative order value | `order_value < 0` on 2,000 rows. | Include these rows in order activity and cancellation metrics. Exclude the entire row from monetary calculations, including its commission, fee, discount, and AOV denominator. Preserve the signed amount for investigation. Its accounting classification is unknown. |
| Missing delivery time | `delivery_time_minutes` is empty on 1,500 rows. | Retain these rows for order activity and eligible revenue. For completed-order duration analysis, report 1,321 as “unknown” and calculate the mean using the 218,696 completed rows with observed times. Keep the unknown group separate in complaint-rate comparisons. |
| Order before signup | `order_date < signup_date` on 73,316 rows after joining the user profile. | Keep these rows in platform and city activity, and apply standard eligibility for revenue. Exclude them from post-signup channel revenue per registered user and cohort metrics. Keep the source dates and report excluded eligible revenue separately. Same-day orders qualify. |

**Complaint matching.** Count candidate order rows for each complaint's `order_id` across the entire orders file. Count all 18,564 complaints in filing-volume metrics. For attribution, assign the 18,354 single matches to their order rows. Keep the 118 ambiguous and 92 unmatched complaints in separate counts. Exclude both groups from order-level complaint numerators, including city, restaurant, cancellation, and delivery-time breakdowns. Keep all order rows that qualify for each metric in its denominator. One uniquely matched complaint has a filing date before its order date. Retain that ID match for attribution and exclude it from elapsed-time calculations between order and filing.

**Reconciliation.** Across the observed period, 250,000 order records include 220,017 completed records. Excluding 1,760 completed records with negative values leaves 218,257 for monetary metrics. Of those, 64,014 predate signup and contribute ₹2,453,377.70 of platform net revenue. The other 154,243 contribute ₹5,407,715.50. Summing before rounding gives ₹7,861,093.19 platform-wide. Rounding the two groups separately adds ₹0.01.
