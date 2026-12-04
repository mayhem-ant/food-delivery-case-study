# Food delivery platform analysis

Net revenue fell **24.85%** from October 1–29 to December 1–29, 2025, while order records rose from 80,896 to 80,929. The four CSVs cover 250,000 order records across ten Indian cities. The extract ends on December 29, so use the first 29 days of each month for trend comparisons.

## Findings

| Days 1–29 | October | November | December |
|---|---:|---:|---:|
| Eligible completed orders | 70,560 | 69,873 | 70,539 |
| Average order value | ₹623.67 | ₹599.92 | ₹591.24 |
| Net revenue | ₹2,896,746.81 | ₹2,501,805.37 | ₹2,176,770.91 |

- **Revenue.** Commission receipts fell ₹471,949.64, discounts increased ₹245,116.26 and delivery fees fell ₹2,910.00. Delhi and Mumbai contributed 96.3% of the ₹719,975.90 decline. Check basket values, promotions and the platform's share of their cost in both cities.
- **Signup dates.** Platform totals retain eligible orders recorded before signup. Restricting both months to post-signup orders reverses the trend, from ₹1.45 million to ₹1.99 million. Resolve the date conflicts before attributing the platform trend to customer behavior.
- **Operations.** Attributable complaints occurred on 28.13% of completed deliveries over 60 minutes and 3.28% at or below 60 minutes. Another 1,321 had unknown durations. The highest restaurant cancellation rate was 12 of 28 orders among partners with at least 11 records. Review dispatch and cancellation events before deciding on partner action.
- **Acquisition.** Referral led YouTube Ads for October signups over the first 30 days (₹96.07 versus ₹91.75 per registered user). YouTube Ads led in November (₹91.91 versus ₹76.25). Acquisition costs and referral incentives are needed to assess a budget change.

Net revenue equals commission plus delivery fees less recorded discounts on completed, nonnegative-value orders. The calculation assumes the platform funds the full discount. Operating costs and actual discount funding are unavailable.

## Reports and sources

| Resource | What it contains |
|---|---|
| [Executive summary](docs/executive_summary.docx) | One-page decision brief and proposed 30-day actions |
| [Detailed findings](docs/detailed_insights.docx) | Definitions, revenue drivers, operational and marketing evidence, limitations and actions |
| [Original assignment](docs/problem_statement.docx) | Questions posed in the case study |
| [Metric definitions](docs/METRICS.md) and [data dictionary](docs/DATA_DICTIONARY.md) | Populations, comparison windows, source fields and data quality treatments |
| [Raw data](data/) | Order records, user profiles, restaurant profiles and complaint filings |
| [CSV loader](sql/load_data.sql) and [SQL reports](sql/analysis_queries.sql) | SQLite schema, import, platform and segment results, quality checks |
| [Executed notebook](notebooks/data_analysis.ipynb) | Revenue decomposition, city and channel mix, complaint rates, restaurant and cohort comparisons |

## Reproduce the results

Clone the project and enter the repository root.

```sh
git clone https://github.com/mayhem-ant/food-delivery-case-study.git
cd food-delivery-case-study
```

The SQL and notebook each read the supplied CSVs directly through their own loading steps.

### SQL reports

Use the SQLite command-line shell version 3.46 or later. This command creates a fresh in-memory database and prints successive reports with their own headers.

```sh
sqlite3 -bail -csv -header :memory: ".read sql/load_data.sql" ".read sql/analysis_queries.sql"
```

### Python notebook

Use Python 3.13 and the [notebook requirements](requirements.txt). In a POSIX shell, create and activate an environment, then execute all cells. The output goes to a separate notebook in the current directory.

```sh
python3.13 -m venv .venv
. .venv/bin/activate
python -m pip install -r requirements.txt
python -m nbconvert --to notebook --execute notebooks/data_analysis.ipynb --output-dir . --output verified_analysis
```

For interactive exploration, run `python -m notebook notebooks/data_analysis.ipynb` in the same environment.

### Check the handoff

1. Find the SQL platform row labelled `full extract,all` and the matching notebook row. Both should show **250,000 order records**, **218,257 eligible completions**, **₹132,129,714.27 gross order value** and **₹7,861,093.19 net revenue**. Net revenue represents **5.95%** of gross order value.
2. Compare the three `days 1-29` rows with the table above. The notebook's signed accounting changes must sum to **−₹719,975.90** before display rounding.
3. Check complaint attribution. Of **18,564 filings**, **18,354** have one order match, **118** are ambiguous and **92** are unmatched. Only single matches contribute to order-level complaint numerators.

Case study by [Hemant Yadav](https://github.com/mayhem-ant). Released under the [MIT License](LICENSE).
