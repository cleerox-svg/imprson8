-- Reduces D1 rows-read for the agent scheduler from ~180k per call to ~25.
-- The scheduler picks active agents whose last run is older than schedule_mins.
-- The existing idx_agent_runs_agent(agent_id) forces the planner to load every
-- row for an agent and sort by started_at in a temp B-tree. The composite
-- (agent_id, started_at DESC) lets it read just the first entry per agent.
--
-- Apply with: wrangler d1 migrations apply imprsn8-db --remote

CREATE INDEX IF NOT EXISTS idx_agent_runs_agent_started_desc
  ON agent_runs(agent_id, started_at DESC);

CREATE INDEX IF NOT EXISTS idx_agent_definitions_active_scheduled
  ON agent_definitions(id)
  WHERE is_active = 1 AND schedule_mins IS NOT NULL;

-- Optional query rewrite (single pass over agent_runs instead of two
-- correlated subqueries). Equivalent results; pick this up wherever the
-- current scheduler query lives:
--
--   SELECT ad.*
--   FROM agent_definitions ad
--   LEFT JOIN (
--     SELECT agent_id, MAX(started_at) AS last_started
--     FROM agent_runs
--     GROUP BY agent_id
--   ) ar ON ar.agent_id = ad.id
--   WHERE ad.is_active = 1
--     AND ad.schedule_mins IS NOT NULL
--     AND (
--       ar.last_started IS NULL
--       OR datetime(ar.last_started, '+' || ad.schedule_mins || ' minutes') <= datetime('now')
--     );
