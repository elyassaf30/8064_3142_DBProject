-- =====================================================================
--  Stage D - Trigger 2: trg_room_capacity  (BEFORE INSERT OR UPDATE on ASSIGNED_TO)
--
--  A room cannot hold more students than its capacity.
--  When a student is assigned to a room (or an assignment is moved or
--  extended), the trigger counts the other students whose stay in the
--  same room overlaps the new dates. If the room is already full during
--  that period, the assignment is refused.
-- =====================================================================

CREATE OR REPLACE FUNCTION trg_room_capacity_fn()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
  v_room      room%ROWTYPE;      -- record of the room
  v_occupied  INT;
BEGIN
  SELECT * INTO v_room
  FROM room
  WHERE building_id = NEW.building_id
    AND room_number = NEW.room_number;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Room % in building % does not exist',
                    NEW.room_number, NEW.building_id
      USING ERRCODE = 'foreign_key_violation';
  END IF;

  -- other students in the same room during an overlapping period
  SELECT COUNT(*) INTO v_occupied
  FROM assigned_to a
  WHERE a.building_id = NEW.building_id
    AND a.room_number = NEW.room_number
    AND daterange(a.start_date, a.end_date) && daterange(NEW.start_date, NEW.end_date)
    -- on UPDATE, the row being changed is not counted against itself
    AND (TG_OP = 'INSERT'
         OR NOT (a.student_id  = OLD.student_id
             AND a.building_id = OLD.building_id
             AND a.room_number = OLD.room_number
             AND a.start_date  = OLD.start_date));

  IF v_occupied >= v_room.capacity THEN
    RAISE EXCEPTION 'Room % in building % is full: % of % beds taken between % and %',
                    NEW.room_number, NEW.building_id, v_occupied, v_room.capacity,
                    NEW.start_date, NEW.end_date
      USING ERRCODE = 'check_violation';
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_room_capacity ON assigned_to;

CREATE TRIGGER trg_room_capacity
BEFORE INSERT OR UPDATE OF building_id, room_number, start_date, end_date ON assigned_to
FOR EACH ROW
EXECUTE FUNCTION trg_room_capacity_fn();
