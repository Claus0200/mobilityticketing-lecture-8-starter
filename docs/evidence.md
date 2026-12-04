# Query optimization notes

Use the `Execution Time` from each of the five measured plans. Sort the five values to find the median. Record the smallest and largest as the range.

| Route | Query / active index | Median ms | Range ms | Scan / filter / sort observation | Top-node shared hit / read buffers | Check passes? |
| --- | --- | --- | --- | --- | --- | --- |
| R-7 | Baseline / primary key only | 5.960 | 5.936–6.513 | Seq Scan; 119,970 rows removed; quicksort | 1007 / 0 | Yes |
| R-7 | Rewrite / primary key only | 4.156 | 3.953-4.240 | Seq Scan; 119,970 removed; quicksort | 1007 / 0 | Yes |
| R-7 | Rewrite / route-only index | 1.143 | 0.908-1.228 | Bitmap Index Scan → Bitmap Heap Scan; 3,299 rows removed; quicksort remains | 1011 / 0 | Yes |
| R-7 | Rewrite / chosen index | 0.078 | 0.057-0.084 | Index Scan; route and UTC date range used as index conditions; no separate sort | 23 / 0 | Yes |
| R-0 | Baseline / primary key only | 11.184 | 10.788–11.466 | Seq Scan; 119,017 rows removed; top-N heapsort | 1007 / 0 | Yes |
| R-0 | Rewrite / primary key only | 4.488 | 4.250-4.572 | Seq Scan; 119,017 removed; top-N heapsort | 1007 / 0 | Yes |
| R-0 | Rewrite / route-only index | 4.181 | 4.074–4.552 | Seq Scan; 119,017 rows removed; top-N heapsort remains | 1007 / 0 | Yes |
| R-0 | Rewrite / chosen index | 0.070 | 0.058–0.083 | Index Scan; route and UTC date range used as index conditions; no separate sort | 24 / 0 | Yes |

## Keep or remove?

- Index sizes: 
    route-only 832 kB; chosen index 4408 kB
- Index to keep: 
    idx_trips_route_departure on (route_id, scheduled_departure_utc, id) with WHERE status = 'Scheduled'.
- One result that supports the decision: 
    The chosen index reduced R-7 median execution time from 1.143 ms with the route-only index to 0.078 ms. For R-0, it reduced median execution time from 4.181 ms to 0.070 ms. Both queries use an Index Scan without a separate Sort operation.
- One alternative rejected, and why: 
    The route-only index was rejected. It improved R-7, but PostgreSQL continued using a Sequential Scan for R-0. It also required a separate sort for R-7.
- What changes when a scheduled departure is inserted, rescheduled or cancelled?
    When a scheduled departure is inserted, PostgreSQL adds an entry to the partial index.

    When a scheduled departure is rescheduled, PostgreSQL updates its index entry because the departure timestamp is part of the index.

    When a departure is cancelled, it no longer satisfies WHERE status = 'Scheduled', so PostgreSQL removes its entry from the partial index.
- Your AI prompt:
    "Given these PostgreSQL EXPLAIN ANALYZE results for departure searches, compare a route-only index with a composite partial index on (route_id, scheduled_departure_utc, id) WHERE status = 'Scheduled'. Consider execution times, buffers, filtering, sorting, index size and write overhead. Recommend which index to keep and explain the trade-offs."
- One AI suggestion accepted, changed or rejected, and the check that decided it:
    The composite partial index was accepted because it supports both the route equality condition and the UTC departure-time range. The correctness check confirmed that the rewritten query returned the same rows in the same order as the baseline. The measured execution plans also confirmed that PostgreSQL used the composite index for both routes without a separate Sort operation.

### Comparison of plans

The route-only index improved R-7 but did not improve R-0, where PostgreSQL still used a Sequential Scan. Although the chosen index is larger (4,408 kB vs 832 kB), its much better read performance makes it the better choice. The trade-off is additional storage and index maintenance when trips are inserted, rescheduled or cancelled.

## Partitioning

| Read | Plain-table plan | Partitions actually accessed | Same result? |
| --- | --- | --- | --- |
| October count | Index Only Scan on validations_plain_pkey; 198 shared buffer hits; 3.628 ms | validations_oct only; Seq Scan; 261 shared buffer hits; 4.092 ms | Yes, both returned 40,889 |
| Ticket 100 history | Seq Scan on validations_plain; 119,988 rows removed; 771 shared buffer hits; 3.214 ms | validations_sep, validations_oct, validations_nov; Append with three Seq Scans; 766 shared buffer hits; 3.534 ms | Yes, both returned 12; 0 different rows |

### Would you choose monthly partitions for reporting, ticket support, or monthly retention? Refer to the plans.

Monthly partitioning lets PostgreSQL access only validations_oct for the October report. However, the plain table was faster (3.628 ms vs 4.092 ms).

For ticket 100, PostgreSQL accesses all three partitions because the query searches across all months. The partitioned version was also slightly slower (3.534 ms vs. 3.214 ms).

I would choose monthly partitioning mainly for retention, since old partitions can be dropped easily. I believe the main benefit here is data management, not faster queries.
