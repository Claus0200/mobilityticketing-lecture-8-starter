-- Write your experimental DROP INDEX and CREATE INDEX statements here.
-- Test one candidate at a time. Drop only indexes you created for this experiment.
-- The primary-key index is part of the starting schema and must stay.

DROP INDEX IF EXISTS lab08.idx_trips_route_only;

CREATE INDEX idx_trips_route_departure
ON lab08.trips (route_id, scheduled_departure_utc, id)
WHERE status = 'Scheduled';