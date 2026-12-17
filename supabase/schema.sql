-- =============================================================================
-- LabSlot - Campus Computer Laboratory Booking System
-- Complete Supabase PostgreSQL Schema, RBAC RLS, Atomic RPCs, and Auth Trigger
-- Mirrors live UUID-keyed Supabase schema (Idempotent)
-- =============================================================================

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- Clean up existing tables if resetting schema from scratch
DROP TABLE IF EXISTS public.audit_logs CASCADE;
DROP TABLE IF EXISTS public.chat_messages CASCADE;
DROP TABLE IF EXISTS public.maintenance_tickets CASCADE;
DROP TABLE IF EXISTS public.bookings CASCADE;
DROP TABLE IF EXISTS public.pc_stations CASCADE;
DROP TABLE IF EXISTS public.lab_rooms CASCADE;
DROP TABLE IF EXISTS public.profiles CASCADE;

-- 1. PROFILES TABLE (RBAC: student, custodian, admin)
-- student_id_number is optional (6-digit) for students and NULL for custodian/admin
CREATE TABLE public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    student_id_number VARCHAR(50) UNIQUE,
    email VARCHAR(150) UNIQUE NOT NULL,
    full_name VARCHAR(150) NOT NULL,
    role VARCHAR(20) NOT NULL DEFAULT 'student' CHECK (role IN ('student', 'custodian', 'admin')),
    course_department VARCHAR(100) DEFAULT 'BS Information Technology',
    strike_count INT NOT NULL DEFAULT 0,
    is_suspended BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 2. LAB ROOMS TABLE
CREATE TABLE public.lab_rooms (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    code VARCHAR(30) UNIQUE NOT NULL,
    name VARCHAR(100) NOT NULL,
    building_floor VARCHAR(100) NOT NULL,
    status VARCHAR(30) NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'class_in_session', 'closed')),
    total_capacity INT NOT NULL DEFAULT 12 CHECK (total_capacity > 0),
    open_time VARCHAR(10) NOT NULL DEFAULT '07:30',
    close_time VARCHAR(10) NOT NULL DEFAULT '19:00',
    current_subject_note VARCHAR(150),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. PC STATIONS TABLE
CREATE TABLE public.pc_stations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    room_id UUID NOT NULL REFERENCES public.lab_rooms(id) ON DELETE CASCADE,
    station_number VARCHAR(20) NOT NULL,
    status VARCHAR(30) NOT NULL DEFAULT 'available' CHECK (status IN ('available', 'reserved', 'occupied', 'maintenance')),
    cpu VARCHAR(80) NOT NULL DEFAULT 'Intel Core i7-13700',
    ram_gb INT NOT NULL DEFAULT 16,
    gpu VARCHAR(80) NOT NULL DEFAULT 'NVIDIA RTX 3060 12GB',
    installed_software TEXT[] NOT NULL DEFAULT ARRAY['Flutter', 'VS Code'],
    is_defective BOOLEAN NOT NULL DEFAULT FALSE,
    defect_category VARCHAR(80),
    defect_notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE(room_id, station_number)
);

CREATE INDEX idx_pc_stations_software ON public.pc_stations USING GIN (installed_software);
CREATE INDEX idx_pc_stations_room ON public.pc_stations (room_id);

-- 4. BOOKINGS TABLE
CREATE TABLE public.bookings (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    student_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    student_name VARCHAR(150) NOT NULL,
    student_id_number VARCHAR(50) NOT NULL,
    room_id UUID NOT NULL REFERENCES public.lab_rooms(id) ON DELETE CASCADE,
    room_name VARCHAR(100) NOT NULL,
    station_id UUID NOT NULL REFERENCES public.pc_stations(id) ON DELETE CASCADE,
    station_number VARCHAR(20) NOT NULL,
    coursework_tag VARCHAR(80),
    scheduled_start TIMESTAMPTZ NOT NULL,
    scheduled_end TIMESTAMPTZ NOT NULL,
    duration_hours INT NOT NULL DEFAULT 1 CHECK (duration_hours BETWEEN 1 AND 2),
    grace_period_deadline TIMESTAMPTZ NOT NULL,
    check_in_time TIMESTAMPTZ,
    check_out_time TIMESTAMPTZ,
    status VARCHAR(30) NOT NULL DEFAULT 'reserved'
        CHECK (status IN ('reserved', 'checked_in', 'completed', 'cancelled', 'no_show_cancelled')),
    qr_auth_code VARCHAR(40) UNIQUE NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_bookings_station_window ON public.bookings (station_id, scheduled_start, scheduled_end);
CREATE INDEX idx_bookings_student_status ON public.bookings (student_id, status);
CREATE INDEX idx_bookings_room_id ON public.bookings (room_id);

-- Partial unique indexes guaranteeing zero double-bookings and max 1 active booking per student
CREATE UNIQUE INDEX idx_bookings_one_active_per_station
    ON public.bookings (station_id)
    WHERE status IN ('reserved', 'checked_in');
CREATE UNIQUE INDEX idx_bookings_one_active_per_student
    ON public.bookings (student_id)
    WHERE status IN ('reserved', 'checked_in');

-- 5. MAINTENANCE TICKETS TABLE (Hardware Quarantine and Last-User Trace)
CREATE TABLE public.maintenance_tickets (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    room_id UUID NOT NULL REFERENCES public.lab_rooms(id) ON DELETE CASCADE,
    room_name VARCHAR(100) NOT NULL,
    station_id UUID NOT NULL REFERENCES public.pc_stations(id) ON DELETE CASCADE,
    station_number VARCHAR(20) NOT NULL,
    reported_by_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    reported_by_name VARCHAR(150) NOT NULL,
    last_user_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    last_user_name VARCHAR(150),
    issue_category VARCHAR(80) NOT NULL,
    description TEXT NOT NULL,
    is_resolved BOOLEAN NOT NULL DEFAULT FALSE,
    repair_notes TEXT,
    resolved_by_name VARCHAR(150),
    resolved_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_maint_tickets_room_id ON public.maintenance_tickets (room_id);
CREATE INDEX idx_maint_tickets_station_id ON public.maintenance_tickets (station_id);
CREATE INDEX idx_maint_tickets_reported_by_id ON public.maintenance_tickets (reported_by_id);
CREATE INDEX idx_maint_tickets_last_user_id ON public.maintenance_tickets (last_user_id);

-- 6. HELP DESK SUPPORT TICKET CHAT MESSAGES TABLE
CREATE TABLE public.chat_messages (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    ticket_id UUID NOT NULL,
    ticket_topic TEXT NOT NULL DEFAULT 'general_question'
        CHECK (ticket_topic IN ('technical_issue', 'software_access', 'booking_help', 'general_question', 'other')),
    ticket_title TEXT NOT NULL DEFAULT 'General Support Inquiry',
    booking_id UUID REFERENCES public.bookings(id) ON DELETE SET NULL,
    room_id UUID NOT NULL REFERENCES public.lab_rooms(id) ON DELETE CASCADE,
    room_name VARCHAR(100) NOT NULL,
    station_number VARCHAR(20) NOT NULL,
    student_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    student_name VARCHAR(150) NOT NULL,
    sender_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    sender_name VARCHAR(150) NOT NULL,
    sender_role VARCHAR(20) NOT NULL CHECK (sender_role IN ('student', 'custodian', 'admin')),
    message TEXT NOT NULL,
    is_resolved BOOLEAN NOT NULL DEFAULT FALSE,
    resolved_at TIMESTAMPTZ,
    resolved_by_name TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_chat_messages_ticket_created
    ON public.chat_messages (ticket_id, created_at);
CREATE INDEX IF NOT EXISTS idx_chat_messages_student_created
    ON public.chat_messages (student_id, created_at);
CREATE INDEX IF NOT EXISTS idx_chat_messages_booking_id
    ON public.chat_messages (booking_id);
CREATE INDEX IF NOT EXISTS idx_chat_messages_room_id
    ON public.chat_messages (room_id);
CREATE INDEX IF NOT EXISTS idx_chat_messages_sender_id
    ON public.chat_messages (sender_id);

-- 7. AUDIT LOGS TABLE (System Activity and Utilization Tracking)
CREATE TABLE public.audit_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    actor_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    actor_name VARCHAR(150) NOT NULL,
    actor_role VARCHAR(20) NOT NULL,
    action VARCHAR(100) NOT NULL,
    details TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_audit_logs_actor_id ON public.audit_logs (actor_id);

-- =============================================================================
-- AUTH TRIGGER: Automatically provision profile on Supabase Auth Sign-Up
-- Forces role='student' on self-signup and leaves omitted Student ID as NULL
-- =============================================================================
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public
AS $$
DECLARE
    v_student_id VARCHAR(50);
BEGIN
    v_student_id := NULLIF(TRIM(COALESCE(NEW.raw_user_meta_data->>'student_id_number', '')), '');

    INSERT INTO public.profiles (id, student_id_number, email, full_name, role, course_department)
    VALUES (
        NEW.id,
        v_student_id,
        COALESCE(NEW.email, ''),
        COALESCE(NULLIF(TRIM(NEW.raw_user_meta_data->>'full_name'), ''), split_part(COALESCE(NEW.email, 'Student'), '@', 1)),
        'student',
        COALESCE(NULLIF(TRIM(NEW.raw_user_meta_data->>'course_department'), ''), 'BS Information Technology')
    )
    ON CONFLICT (id) DO UPDATE
    SET email = EXCLUDED.email,
        full_name = EXCLUDED.full_name,
        student_id_number = COALESCE(EXCLUDED.student_id_number, public.profiles.student_id_number),
        course_department = EXCLUDED.course_department;
    RETURN NEW;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.handle_new_user() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- =============================================================================
-- RPC: Resolve Student Email by 6-Digit Student ID (strict 6-digit validation)
-- =============================================================================
CREATE OR REPLACE FUNCTION public.resolve_student_email_by_id(p_student_id TEXT)
RETURNS TEXT
LANGUAGE sql
STABLE
SECURITY DEFINER SET search_path = public
AS $$
    SELECT email
    FROM public.profiles
    WHERE p_student_id IS NOT NULL
      AND TRIM(p_student_id) ~ '^\d{6}$'
      AND student_id_number = TRIM(p_student_id)
    LIMIT 1;
$$;

REVOKE EXECUTE ON FUNCTION public.resolve_student_email_by_id(TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.resolve_student_email_by_id(TEXT) TO anon, authenticated;

-- =============================================================================
-- RBAC HELPER, GUARD TRIGGERS & ROW-LEVEL SECURITY (RLS) POLICIES
-- =============================================================================
CREATE OR REPLACE FUNCTION public.current_user_role()
RETURNS VARCHAR
LANGUAGE sql
STABLE
SECURITY INVOKER SET search_path = public
AS $$
    SELECT COALESCE((SELECT role FROM public.profiles WHERE id = (SELECT auth.uid())), 'student');
$$;

REVOKE EXECUTE ON FUNCTION public.current_user_role() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.current_user_role() TO authenticated;

CREATE OR REPLACE FUNCTION public.guard_profile_updates()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY INVOKER SET search_path = public
AS $$
DECLARE
    v_uid UUID := (SELECT auth.uid());
    v_internal BOOLEAN := COALESCE(current_setting('labslot.internal_rpc', true), '') = '1';
    v_caller_role VARCHAR;
    v_other_admins INT;
BEGIN
    IF OLD.role = 'admin' AND NEW.role <> 'admin' THEN
        IF v_uid IS NOT NULL AND OLD.id = v_uid THEN
            RAISE EXCEPTION 'Administrators cannot demote their own active account.';
        END IF;
        SELECT COUNT(*) INTO v_other_admins
        FROM public.profiles
        WHERE role = 'admin' AND id <> OLD.id;
        IF v_other_admins = 0 THEN
            RAISE EXCEPTION 'Cannot remove the last System Administrator account.';
        END IF;
    END IF;

    IF v_uid IS NULL OR v_internal THEN
        RETURN NEW;
    END IF;

    v_caller_role := public.current_user_role();
    IF v_caller_role <> 'admin' THEN
        IF OLD.id <> v_uid THEN
            RAISE EXCEPTION 'Permission denied: You can only edit your own profile.';
        END IF;
        IF NEW.role IS DISTINCT FROM OLD.role
           OR NEW.strike_count IS DISTINCT FROM OLD.strike_count
           OR NEW.is_suspended IS DISTINCT FROM OLD.is_suspended THEN
            RAISE EXCEPTION 'Permission denied: Only System Administrators can modify roles or fair-use strikes.';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_guard_profile_updates
    BEFORE UPDATE ON public.profiles
    FOR EACH ROW EXECUTE FUNCTION public.guard_profile_updates();

CREATE OR REPLACE FUNCTION public.guard_pc_station_updates()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY INVOKER SET search_path = public
AS $$
DECLARE
    v_uid UUID := (SELECT auth.uid());
    v_internal BOOLEAN := COALESCE(current_setting('labslot.internal_rpc', true), '') = '1';
BEGIN
    IF v_uid IS NULL OR v_internal THEN
        RETURN NEW;
    END IF;
    IF public.current_user_role() = 'student' THEN
        IF NEW.room_id IS DISTINCT FROM OLD.room_id
           OR NEW.station_number IS DISTINCT FROM OLD.station_number
           OR NEW.cpu IS DISTINCT FROM OLD.cpu
           OR NEW.ram_gb IS DISTINCT FROM OLD.ram_gb
           OR NEW.gpu IS DISTINCT FROM OLD.gpu
           OR NEW.installed_software IS DISTINCT FROM OLD.installed_software THEN
            RAISE EXCEPTION 'Permission denied: Students cannot modify workstation hardware or software inventory.';
        END IF;
        IF OLD.is_defective = TRUE AND NEW.is_defective = FALSE THEN
            RAISE EXCEPTION 'Permission denied: Only Custodians or Administrators can restore a quarantined PC.';
        END IF;
        IF NEW.status = 'occupied' AND OLD.status <> 'occupied' THEN
            RAISE EXCEPTION 'Permission denied: Only Custodians or Administrators can mark a station Occupied.';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_guard_pc_station_updates
    BEFORE UPDATE ON public.pc_stations
    FOR EACH ROW EXECUTE FUNCTION public.guard_pc_station_updates();

CREATE OR REPLACE FUNCTION public.guard_booking_updates()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY INVOKER SET search_path = public
AS $$
DECLARE
    v_uid UUID := (SELECT auth.uid());
    v_internal BOOLEAN := COALESCE(current_setting('labslot.internal_rpc', true), '') = '1';
BEGIN
    IF v_uid IS NULL OR v_internal THEN
        RETURN NEW;
    END IF;
    IF public.current_user_role() = 'student' THEN
        IF OLD.student_id <> v_uid OR NEW.student_id <> v_uid THEN
            RAISE EXCEPTION 'Permission denied: Cannot modify another student''s booking.';
        END IF;
        IF NOT (OLD.status = 'reserved' AND NEW.status = 'cancelled') THEN
            RAISE EXCEPTION 'Permission denied: Students can only cancel their own pending reservations.';
        END IF;
        IF NEW.station_id IS DISTINCT FROM OLD.station_id
           OR NEW.room_id IS DISTINCT FROM OLD.room_id
           OR NEW.check_in_time IS DISTINCT FROM OLD.check_in_time THEN
            RAISE EXCEPTION 'Permission denied: Booking assignment and check-in fields are immutable for students.';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_guard_booking_updates
    BEFORE UPDATE ON public.bookings
    FOR EACH ROW EXECUTE FUNCTION public.guard_booking_updates();

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.lab_rooms ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.pc_stations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.bookings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.maintenance_tickets ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.chat_messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.audit_logs ENABLE ROW LEVEL SECURITY;

-- Profiles
CREATE POLICY "Profiles readable by authenticated users" ON public.profiles
    FOR SELECT TO authenticated USING (true);
CREATE POLICY "Users can insert own profile" ON public.profiles
    FOR INSERT TO authenticated WITH CHECK ((SELECT auth.uid()) = id);
CREATE POLICY "Admins and custodians can update profiles" ON public.profiles
    FOR UPDATE TO authenticated
    USING ((id = (SELECT auth.uid())) OR (public.current_user_role() = 'admin'))
    WITH CHECK ((id = (SELECT auth.uid())) OR (public.current_user_role() = 'admin'));

-- Lab Rooms & PC Stations
CREATE POLICY "Lab rooms readable by all" ON public.lab_rooms
    FOR SELECT TO authenticated USING (true);
CREATE POLICY "Custodians and admins can insert lab rooms" ON public.lab_rooms
    FOR INSERT TO authenticated WITH CHECK (public.current_user_role() IN ('custodian', 'admin'));
CREATE POLICY "Custodians and admins can modify lab rooms" ON public.lab_rooms
    FOR UPDATE TO authenticated
    USING (public.current_user_role() IN ('custodian', 'admin'))
    WITH CHECK (public.current_user_role() IN ('custodian', 'admin'));
CREATE POLICY "Custodians and admins can delete lab rooms" ON public.lab_rooms
    FOR DELETE TO authenticated USING (public.current_user_role() IN ('custodian', 'admin'));

CREATE POLICY "PC stations readable by all" ON public.pc_stations
    FOR SELECT TO authenticated USING (true);
CREATE POLICY "Admins manage PC stations inventory" ON public.pc_stations
    FOR INSERT TO authenticated WITH CHECK (public.current_user_role() = 'admin');
CREATE POLICY "Authenticated users can update PC status on booking/defect" ON public.pc_stations
    FOR UPDATE TO authenticated USING (true) WITH CHECK (true);
CREATE POLICY "Admins can delete PC stations" ON public.pc_stations
    FOR DELETE TO authenticated USING ((public.current_user_role())::text = 'admin');

-- Bookings
CREATE POLICY "Bookings readable by authenticated users" ON public.bookings
    FOR SELECT TO authenticated USING (true);
CREATE POLICY "Students create own bookings" ON public.bookings
    FOR INSERT TO authenticated
    WITH CHECK ((student_id = (SELECT auth.uid())) OR (public.current_user_role() IN ('custodian', 'admin')));
CREATE POLICY "Students cancel own or staff update bookings" ON public.bookings
    FOR UPDATE TO authenticated
    USING ((student_id = (SELECT auth.uid())) OR (public.current_user_role() IN ('custodian', 'admin')))
    WITH CHECK ((student_id = (SELECT auth.uid())) OR (public.current_user_role() IN ('custodian', 'admin')));

-- Maintenance Tickets
CREATE POLICY "Maintenance tickets readable by all" ON public.maintenance_tickets
    FOR SELECT TO authenticated USING (true);
CREATE POLICY "Authenticated users can create defect reports" ON public.maintenance_tickets
    FOR INSERT TO authenticated WITH CHECK (true);
CREATE POLICY "Staff can resolve maintenance tickets" ON public.maintenance_tickets
    FOR UPDATE TO authenticated
    USING (public.current_user_role() IN ('custodian', 'admin'))
    WITH CHECK (public.current_user_role() IN ('custodian', 'admin'));

-- Chat Messages
CREATE POLICY "Students see own chat or staff see all" ON public.chat_messages
    FOR SELECT TO authenticated
    USING ((student_id = (SELECT auth.uid())) OR (public.current_user_role() IN ('custodian', 'admin')));
CREATE POLICY "Users insert chat messages" ON public.chat_messages
    FOR INSERT TO authenticated WITH CHECK (sender_id = (SELECT auth.uid()));
CREATE POLICY "Staff or student can update chat messages" ON public.chat_messages
    FOR UPDATE TO authenticated
    USING ((student_id = (SELECT auth.uid())) OR (public.current_user_role() IN ('custodian', 'admin')))
    WITH CHECK ((student_id = (SELECT auth.uid())) OR (public.current_user_role() IN ('custodian', 'admin')));

-- Audit Logs
CREATE POLICY "Audit logs readable by staff" ON public.audit_logs
    FOR SELECT TO authenticated USING (public.current_user_role() IN ('custodian', 'admin'));
CREATE POLICY "Authenticated users insert audit logs" ON public.audit_logs
    FOR INSERT TO authenticated WITH CHECK (true);

-- =============================================================================
-- ENABLE SUPABASE REALTIME PUBLICATION FOR ALL OPERATIONAL TABLES
-- =============================================================================
DO $$
DECLARE
    tbl TEXT;
BEGIN
    FOREACH tbl IN ARRAY ARRAY[
        'profiles',
        'lab_rooms',
        'pc_stations',
        'bookings',
        'maintenance_tickets',
        'chat_messages',
        'audit_logs'
    ]
    LOOP
        IF NOT EXISTS (
            SELECT 1
            FROM pg_publication_tables
            WHERE pubname = 'supabase_realtime'
              AND schemaname = 'public'
              AND tablename = tbl
        ) THEN
            EXECUTE format('ALTER PUBLICATION supabase_realtime ADD TABLE public.%I', tbl);
        END IF;
    END LOOP;
END;
$$;

-- =============================================================================
-- ATOMIC RPCS: Slot Reservation, Idempotent Single Expiry & 24/7 pg_cron Sweep
-- =============================================================================
CREATE OR REPLACE FUNCTION public.reserve_pc_station(
    p_booking_id UUID,
    p_student_id UUID,
    p_student_name TEXT,
    p_student_id_number TEXT,
    p_room_id UUID,
    p_room_name TEXT,
    p_station_id UUID,
    p_station_number TEXT,
    p_coursework_tag TEXT,
    p_scheduled_start TIMESTAMPTZ,
    p_scheduled_end TIMESTAMPTZ,
    p_duration_hours INT,
    p_grace_period_deadline TIMESTAMPTZ,
    p_qr_auth_code TEXT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public
AS $$
DECLARE
    v_uid UUID := (SELECT auth.uid());
    v_profile public.profiles%ROWTYPE;
    v_room public.lab_rooms%ROWTYPE;
    v_station public.pc_stations%ROWTYPE;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'Authentication required.';
    END IF;
    IF v_uid <> p_student_id AND public.current_user_role() NOT IN ('custodian', 'admin') THEN
        RAISE EXCEPTION 'Permission denied: Cannot create a reservation for another user.';
    END IF;
    IF p_duration_hours < 1 OR p_duration_hours > 2 THEN
        RAISE EXCEPTION 'Invalid slot duration: Bookings must be between 1 and 2 hours.';
    END IF;

    PERFORM set_config('labslot.internal_rpc', '1', true);

    SELECT * INTO v_profile FROM public.profiles WHERE id = p_student_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Student profile not found.';
    END IF;
    IF v_profile.is_suspended OR v_profile.strike_count >= 3 THEN
        RAISE EXCEPTION 'Reservation could not be processed: Your account has an active 3-strike no-show restriction.';
    END IF;
    IF EXISTS (
        SELECT 1 FROM public.bookings
        WHERE student_id = p_student_id AND status IN ('reserved', 'checked_in')
    ) THEN
        RAISE EXCEPTION 'Reservation could not be processed: You already have an active booking pass.';
    END IF;

    SELECT * INTO v_room FROM public.lab_rooms WHERE id = p_room_id FOR SHARE;
    IF NOT FOUND OR v_room.status <> 'open' THEN
        RAISE EXCEPTION 'Cannot book in %: Room is not currently in Open Lab status.', COALESCE(v_room.name, p_room_name);
    END IF;

    SELECT * INTO v_station FROM public.pc_stations WHERE id = p_station_id FOR UPDATE;
    IF NOT FOUND OR v_station.status <> 'available' OR v_station.is_defective THEN
        RAISE EXCEPTION 'Reservation could not be processed: % is no longer available.', COALESCE(v_station.station_number, p_station_number);
    END IF;

    INSERT INTO public.bookings (
        id, student_id, student_name, student_id_number,
        room_id, room_name, station_id, station_number,
        coursework_tag, scheduled_start, scheduled_end,
        duration_hours, grace_period_deadline, status, qr_auth_code
    ) VALUES (
        p_booking_id, p_student_id, p_student_name, p_student_id_number,
        p_room_id, p_room_name, p_station_id, p_station_number,
        p_coursework_tag, p_scheduled_start, p_scheduled_end,
        p_duration_hours, p_grace_period_deadline, 'reserved', p_qr_auth_code
    );

    UPDATE public.pc_stations SET status = 'reserved' WHERE id = p_station_id;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.reserve_pc_station(
    UUID, UUID, TEXT, TEXT, UUID, TEXT, UUID, TEXT, TEXT, TIMESTAMPTZ, TIMESTAMPTZ, INT, TIMESTAMPTZ, TEXT
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.reserve_pc_station(
    UUID, UUID, TEXT, TEXT, UUID, TEXT, UUID, TEXT, TEXT, TIMESTAMPTZ, TIMESTAMPTZ, INT, TIMESTAMPTZ, TEXT
) TO authenticated;

CREATE OR REPLACE FUNCTION public.expire_single_ghost_slot(
    p_booking_id UUID,
    p_force BOOLEAN DEFAULT FALSE
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public
AS $$
DECLARE
    v_uid UUID := (SELECT auth.uid());
    v_rec RECORD;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'Authentication required.';
    END IF;

    PERFORM set_config('labslot.internal_rpc', '1', true);

    SELECT id, student_id, station_id, status, grace_period_deadline
    INTO v_rec
    FROM public.bookings
    WHERE id = p_booking_id
    FOR UPDATE;

    IF NOT FOUND OR v_rec.status <> 'reserved' THEN
        RETURN FALSE;
    END IF;

    IF p_force AND v_rec.student_id <> v_uid AND public.current_user_role() NOT IN ('custodian', 'admin') THEN
        RAISE EXCEPTION 'Permission denied: Cannot force-expire another user''s active booking.';
    END IF;

    IF (NOT p_force) AND v_rec.grace_period_deadline >= NOW() THEN
        RETURN FALSE;
    END IF;

    UPDATE public.bookings
    SET status = 'no_show_cancelled',
        grace_period_deadline = CASE
            WHEN p_force AND grace_period_deadline >= NOW() THEN NOW() - INTERVAL '1 minute'
            ELSE grace_period_deadline
        END
    WHERE id = v_rec.id;

    UPDATE public.pc_stations
    SET status = CASE WHEN is_defective THEN 'maintenance' ELSE 'available' END
    WHERE id = v_rec.station_id;

    UPDATE public.profiles
    SET strike_count = strike_count + 1,
        is_suspended = (strike_count + 1) >= 3
    WHERE id = v_rec.student_id;

    RETURN TRUE;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.expire_single_ghost_slot(UUID, BOOLEAN) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.expire_single_ghost_slot(UUID, BOOLEAN) TO authenticated;

CREATE OR REPLACE FUNCTION public.release_expired_ghost_slots()
RETURNS INT
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public
AS $$
DECLARE
    rec RECORD;
    released_count INT := 0;
BEGIN
    PERFORM set_config('labslot.internal_rpc', '1', true);

    FOR rec IN
        SELECT id, student_id, station_id
        FROM public.bookings
        WHERE status = 'reserved'
          AND grace_period_deadline < NOW()
        FOR UPDATE SKIP LOCKED
    LOOP
        UPDATE public.bookings
        SET status = 'no_show_cancelled'
        WHERE id = rec.id;

        UPDATE public.pc_stations
        SET status = CASE WHEN is_defective THEN 'maintenance' ELSE 'available' END
        WHERE id = rec.station_id;

        UPDATE public.profiles
        SET strike_count = strike_count + 1,
            is_suspended = (strike_count + 1) >= 3
        WHERE id = rec.student_id;

        released_count := released_count + 1;
    END LOOP;

    RETURN released_count;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.release_expired_ghost_slots() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.release_expired_ghost_slots() TO authenticated;

-- Optional 24/7 Server-Side pg_cron Scheduler (Every Minute)
CREATE EXTENSION IF NOT EXISTS pg_cron;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'labslot-release-expired-ghost-slots') THEN
        PERFORM cron.unschedule('labslot-release-expired-ghost-slots');
    END IF;
    PERFORM cron.schedule(
        'labslot-release-expired-ghost-slots',
        '* * * * *',
        $cron$SELECT public.release_expired_ghost_slots();$cron$
    );
END;
$$;
