{% docs __overview__ %}
# Community Health MEL Pipeline

Data models for a routine immunisation programme run by community health workers (CHWs)
in 9 LGAs across Katsina, Jigawa and Zamfara. CHWs register children aged 0-23 months in
KoboToolbox and track four milestones: Penta1, Penta3, MCV1 and MCV2. Facilities, CHWs,
partners and targets are kept in Airtable.

## Layers

| Layer | Schema | What it holds | Who can read it |
|---|---|---|---|
| Bronze | `bronze` | Raw Kobo submissions and Airtable records, exactly as received (jsonb) | `etl_writer`, `dbt_transformer` |
| Silver | `silver` | Staging views (one per source) and intermediate tables: deduplicated children, matched visits, dose history, vaccine schedule, weekly stock | `dbt_transformer` |
| Gold | `gold` | Dimensions, facts and marts for dashboards and reports | `mel_analyst` and above |

## Privacy

Child and caregiver names stay in silver. Caregiver phone numbers are hashed with a secret
key in staging. Gold contains no names or phone numbers, and the test
`assert_no_personal_data_in_gold` fails the build if any appear.

## Where to start

- **Coverage and DHIS2 reporting:** `mart_facility_monthly`
- **Who needs follow-up:** `fct_child_schedule` and `fct_flags`
- **Stock:** `fct_stock_weekly`
- **Data quality:** `fct_visits` (ID matching, duplicates, GPS checks)

Click **Lineage graph** (bottom right) to see how every model is built from the sources.
{% enddocs %}
