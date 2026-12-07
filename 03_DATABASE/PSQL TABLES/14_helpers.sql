/*
FILE: 14_helpers.sql

PURPOSE:
Creates the reusable function used by updated_at triggers.

This function does not change any table by itself.
The next script attaches it to the tables that have updated_at.
*/

CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;
