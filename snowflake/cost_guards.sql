-- Proof 05 · Snowflake cost guards for ProjectS2C
-- Run in a Snowsight Workspaces SQL file with the role ACCOUNTADMIN (only it may create resource monitors).
-- This project gets its own warehouse and its own monitor, so other projects on the account can't use up its credits.

USE ROLE ACCOUNTADMIN;

-- 1. This project's own warehouse: the smallest size, asleep after 60 seconds without work
CREATE WAREHOUSE IF NOT EXISTS PS2C_WH
  WAREHOUSE_SIZE = 'XSMALL'
  AUTO_SUSPEND = 60
  AUTO_RESUME = TRUE
  INITIALLY_SUSPENDED = TRUE
  COMMENT = 'ProjectS2C';

-- 2. This project's own monthly limit: 10 credits
CREATE RESOURCE MONITOR IF NOT EXISTS PS2C_RM WITH
  CREDIT_QUOTA = 10
  FREQUENCY = MONTHLY
  START_TIMESTAMP = IMMEDIATELY
  TRIGGERS ON 75 PERCENT DO NOTIFY
           ON 90 PERCENT DO SUSPEND
           ON 100 PERCENT DO SUSPEND_IMMEDIATE;

-- 3. Attach the monitor to this project's warehouse only
ALTER WAREHOUSE PS2C_WH SET RESOURCE_MONITOR = PS2C_RM;

-- 4. Check
SHOW RESOURCE MONITORS LIKE 'PS2C%';
SHOW WAREHOUSES LIKE 'PS2C%';
