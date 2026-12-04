# MobilityTicketing: Lecture 8 starter

## Work and evidence

### Lecture 5 - https://github.com/Claus0200/mobilityticketing-lecture-5-starter

Journey-search document model and queries [link](https://github.com/Claus0200/mobilityticketing-lecture-5-starter/tree/main/database/mongodb/lecture05)

Evidence [link](https://github.com/Claus0200/mobilityticketing-lecture-5-starter/tree/main/docs)

### Lecture 6 - https://github.com/Claus0200/mobilityticketing-lecture-6-starter

Redis cache implementation [link](https://github.com/Claus0200/mobilityticketing-lecture-6-starter/tree/main/database/redis/lecture06/CacheLab)

Evidence [link](https://github.com/Claus0200/mobilityticketing-lecture-6-starter/tree/main/docs/lecture6)

### Lecture 7 - https://github.com/Claus0200/mobilityticketing-lecture-7-starter

Implementation [link](https://github.com/Claus0200/mobilityticketing-lecture-7-starter/tree/main/src/MobilityTicketing.Lecture07)
Design [link](https://github.com/Claus0200/mobilityticketing-lecture-7-starter/blob/main/docs/design.md)

Evidence [link](https://github.com/Claus0200/mobilityticketing-lecture-7-starter/blob/main/docs/evidence/lecture07/results.md)

### Lecture 8 - https://github.com/Claus0200/mobilityticketing-lecture-8-starter

Candidate.sql [link](https://github.com/Claus0200/mobilityticketing-lecture-8-starter/blob/main/queries/candidate.sql)
Indexes.sql [link](https://github.com/Claus0200/mobilityticketing-lecture-8-starter/blob/main/queries/indexes.sql)

Evidence [link](https://github.com/Claus0200/mobilityticketing-lecture-8-starter/blob/main/docs/evidence.md)

### Lecture 9 - https://github.com/Claus0200/mobilityticketing-lecture-9-starter

Different variants [link](https://github.com/Claus0200/mobilityticketing-lecture-9-starter/tree/main/sql/variants)
Book.sql [link](https://github.com/Claus0200/mobilityticketing-lecture-9-starter/blob/main/sql/book.sql)

Evidence [link](https://github.com/Claus0200/mobilityticketing-lecture-9-starter/tree/main/docs)


## Two decisions worth discussing

### Decision 1 Indexing and query performance - Lecture 8

I chose to use indexes to improve query performance for frequently executed queries, such as searching for departures and retrieving ticket validation history. However, indexes also introduce additional storage requirements and make INSERT, UPDATE and DELETE operations more expensive. Therefore, indexes should be selected based on actual query patterns and execution plans rather than added everywhere. Evidence [link](https://github.com/Claus0200/mobilityticketing-lecture-8-starter/blob/main/docs/evidence.md)

### Decision 2 Cache invalidation and data consistency - Lecture 6

I chose to invalidate the cached departure search results when a trip is cancelled in MongoDB. This ensures that users do not continue seeing cancelled departures from outdated cached data. I tested this by cancelling the LAB05-T-OK departure and comparing the cached and uncached search results. I found that deleting the relevant cache key forced the next search to retrieve the updated data from MongoDB.

The trade-off is that cache invalidation introduces additional complexity. If the cache is not invalidated correctly, users may receive stale information. Evidence [link](https://github.com/Claus0200/mobilityticketing-lecture-6-starter/blob/main/database/redis/lecture06/CacheLab/CachedJourneySearch.cs)

### One limitation or open question - Lecture 6

One limitation of using Redis caching is that cached data can become outdated when the underlying MongoDB data changes. Although cache invalidation and TTL reduce this problem, there can still be a short period where users receive stale information. An open question is how to guarantee that important changes, such as trip cancellations, are reflected immediately across all cached results without significantly reducing the performance benefits of caching.


# Setup for lecture 8

Investigate departure searches and monthly validation history. The [lecture page](https://app.notion.com/p/Query-Optimization-3b302628a6028055b11ff193efea11bf) contains the tasks. This README provides setup and commands.

You need Docker with Compose. Extract the starter and run commands from this directory.

## Start

```sh
docker compose up -d --wait postgres
docker compose exec -T postgres bash /lab/run.sh reset
docker compose exec -T postgres bash /lab/run.sh run baseline R-7
docker compose exec -T postgres bash /lab/run.sh check
```

The database is `mobility_l08`, with user and password `mobility`. Commands run inside the container, so no host port or local PostgreSQL installation is needed. This fixture is independent of your Lecture 7 implementation.

`reset` recreates **only `lab08`**, including its data and experimental indexes. It leaves your edited SQL files in place. The fixture contains 120,008 trips across September, October and November 2026. On 23 October, R-7 has 38 scheduled departures and R-0 has 991. The search returns the first 20, ordered by departure time and ID.

There are 120,000 validation events in each of two equivalent copies. October contains 40,889 events. Ticket 100 has 12 events across the three months. Both validation tables use the key `(validated_utc, id)`, which enforces the uniqueness of that pair, not of `id` alone.

## Your files

| File | Use |
| --- | --- |
| `queries/candidate.sql` | Rewrite the departure query. It starts as the baseline. |
| `queries/indexes.sql` | Create and drop your experimental indexes, one candidate at a time. |
| `docs/evidence.md` | Record the comparison and your recommendation. |

Keep `queries/baseline.sql`, `database/setup.sql` and `run.sh` unchanged. The helper supplies `route_id`, `query_day` and `result_limit` to both queries. Use those variables in your rewrite. The day is 23 October 2026 **in UTC**, regardless of your computer's timezone.

## Run and measure

Before adding any index, save the baseline for both routes:

```sh
docker compose exec -T postgres bash /lab/run.sh measure baseline R-7 > docs/baseline-r7.txt
docker compose exec -T postgres bash /lab/run.sh measure baseline R-0 > docs/baseline-r0.txt
```

After editing `candidate.sql`, run:

```sh
docker compose exec -T postgres bash /lab/run.sh check
docker compose exec -T postgres bash /lab/run.sh measure candidate R-7 > docs/rewrite-r7.txt
docker compose exec -T postgres bash /lab/run.sh measure candidate R-0 > docs/rewrite-r0.txt
```

`measure` runs one unrecorded warm-up followed by five `EXPLAIN (ANALYZE, BUFFERS)` runs. Use the `Execution Time` line in each plan, not the wall time of Docker starting a command. Buffer counts at the top node include work below it, so do not add every node's counts together. `shared hit` means found in PostgreSQL's buffer cache. `shared read` does not establish that a physical disk access occurred, because the operating system may cache the data too.

After writing your index statements, apply them and measure again:

```sh
docker compose exec -T postgres bash /lab/run.sh indexes
docker compose exec -T postgres bash /lab/run.sh check
docker compose exec -T postgres bash /lab/run.sh measure candidate R-7 > docs/index-r7.txt
docker compose exec -T postgres bash /lab/run.sh measure candidate R-0 > docs/index-r0.txt
```

Use distinct output filenames for each index candidate. `indexes` also lists the installed trip indexes and their sizes. Remove your previous experimental index before testing the next one. Keep the primary-key index.

## Check the result

`check` compares the complete returned rows in order, for R-7 and R-0. It checks both the first 20 and the full day, so an incorrect upper boundary cannot hide beyond the first page.

For R-7, the full day includes trip 900001 at midnight and 900003 at the final microsecond. It excludes 900002 at the following midnight and cancelled trip 900004. R-0 has the corresponding cases 900011–900014. All four checks should pass before you start, since `candidate.sql` initially matches the baseline.

## Inspect partitioning

```sh
docker compose exec -T postgres bash /lab/run.sh partitions > docs/partition-plans.txt
```

The supplied script compares an October count and a ticket-history lookup on the plain and partitioned copies. Both ticket counts should be 12 and `different_ticket_history_rows` should be 0. It creates no new indexes and changes no data. Read the table names in the plans to see which partitions were accessed.

For startup problems, use `docker compose logs postgres`. Stop with `docker compose stop`.
