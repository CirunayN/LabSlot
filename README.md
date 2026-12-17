# LabSlot – Campus Computer Laboratory & PC Station Booking System

**LabSlot** replaces blind campus computer laboratory walk-ins and paper clipboard logbooks with a real-time, role-based laboratory room and PC workstation reservation application built with **Flutter**, **Riverpod**, and **Supabase**.

---

## 1. Architecture & Code Organization

LabSlot separates **Presentation (UI)**, **Business Logic & State Management**, **Data Access (Repositories)**, and **Domain Models** into distinct layers under `lib/`:

```text
lib/
├── main.dart                                         # App bootstrap, auth/recovery routing
├── core/
│   ├── config/
│   │   └── supabase_config.dart                      # Compile-time env config & recovery deep-link parser
│   ├── models/
│   │   └── labslot_models.dart                       # Immutable domain entities, DTO mappers & enums
│   ├── providers/
│   │   └── labslot_controller.dart                   # Riverpod state & business rules (validation, strikes, metrics)
│   ├── repositories/
│   │   ├── labslot_repository.dart                   # Supabase Auth, PostgreSQL CRUD, RPCs & Realtime channels
│   │   └── local_preferences_repository.dart         # SharedPreferences read-marker persistence
│   ├── theme/
│   │   └── app_theme.dart                            # Electric Violet Bento design system & semantic status tokens
│   └── widgets/
│       ├── labslot_brand_mark.dart                   # Vector LabSlot squircle & 4-slot sparkle brand emblem
│       ├── labslot_shell.dart                        # Role-aware header, notification center & 4-tab squircle nav shell
│       └── support_ticket_widgets.dart               # Reusable ticket topic pills, avatars & thread tiles
└── features/
    ├── auth/presentation/
    │   ├── login_screen.dart                         # Sign In, Create Account & Forgot Password dialog
    │   └── reset_password_screen.dart                # Set New Password recovery screen
    ├── profile/presentation/
    │   └── profile_tab.dart                          # Dedicated Profile tab (live editing, reminders, security & standing)
    ├── student/presentation/
    │   ├── student_labs_tab.dart                     # Search, Bento KPIs, floor seat-map modal, 2-col PC cards & activity
    │   └── student_pass_and_chat_tabs.dart           # Bookings QR Pass, 10-min countdown, history & Support Ticket Chat
    ├── custodian/presentation/
    │   ├── custodian_desk_tab.dart                   # Pending check-in queue, scanned pass dialog & active seated check-out
    │   ├── custodian_operations_tabs.dart            # Room status/notes controls, maintenance queue & Help Inbox
    │   └── qr_pass_scanner_page.dart                 # Camera QR scanner with torch, camera switch & manual code entry
    └── admin/presentation/
        ├── admin_inventory_and_roles_tabs.dart       # Lab/PC CRUD, workstation profiler, user RBAC roles & strike controls
        └── admin_reports_tab.dart                    # Utilization KPIs, software demand, audit logs & PDF/CSV export
```

---

## 2. Database Configuration & Schema (`supabase/schema.sql`)

All operational data persists in **Supabase PostgreSQL** across **7 UUID-keyed tables** protected by **Row-Level Security (RLS)** and synchronized live via the `supabase_realtime` publication:

| Table | Primary Key | Foreign Keys & Relationships | Key Columns & Constraints | RLS Access Control |
| :--- | :--- | :--- | :--- | :--- |
| `public.profiles` | `id` (`UUID`) | `REFERENCES auth.users(id) ON DELETE CASCADE` | `student_id_number` (`UNIQUE`, optional 6-digit), `email` (`UNIQUE`), `full_name`, `role` (`student` \| `custodian` \| `admin`), `course_department`, `strike_count`, `is_suspended` | `SELECT`: authenticated; `INSERT`: own UID (`handle_new_user` trigger forces `student` on self-signup); `UPDATE`: own profile or `custodian`/`admin` |
| `public.lab_rooms` | `id` (`UUID`) | Referenced by `pc_stations`, `bookings`, `maintenance_tickets`, `chat_messages` | `code` (`UNIQUE`), `name`, `building_floor`, `status` (`open` \| `class_in_session` \| `closed`), `total_capacity > 0`, `open_time`, `close_time`, `current_subject_note` | `SELECT`: authenticated; `INSERT`/`UPDATE`/`DELETE`: `custodian` & `admin` |
| `public.pc_stations` | `id` (`UUID`) | `room_id REFERENCES lab_rooms(id) ON DELETE CASCADE` | `station_number` (`UNIQUE(room_id, station_number)`), `status` (`available` \| `reserved` \| `occupied` \| `maintenance`), `cpu`, `ram_gb`, `gpu`, `installed_software` (`TEXT[]` + GIN index), `is_defective`, `defect_category`, `defect_notes` | `SELECT`: authenticated; `INSERT`/`DELETE`: `admin`; `UPDATE`: authenticated (booking/defect transitions) |
| `public.bookings` | `id` (`UUID`) | `student_id -> profiles(id)`, `room_id -> lab_rooms(id)`, `station_id -> pc_stations(id)` (`ON DELETE CASCADE`) | `coursework_tag`, `scheduled_start`, `scheduled_end`, `duration_hours` (`1..2`), `grace_period_deadline`, `check_in_time`, `check_out_time`, `status` (`reserved` \| `checked_in` \| `completed` \| `cancelled` \| `no_show_cancelled`), `qr_auth_code` (`UNIQUE`) | `SELECT`: authenticated; `INSERT`/`UPDATE`: booking owner (`student_id = auth.uid()`) or `custodian`/`admin` |
| `public.maintenance_tickets` | `id` (`UUID`) | `room_id -> lab_rooms(id)`, `station_id -> pc_stations(id)` (`CASCADE`); `reported_by_id`, `last_user_id -> profiles(id)` (`SET NULL`) | `issue_category`, `description`, `is_resolved`, `repair_notes`, `resolved_by_name`, `resolved_at` | `SELECT`/`INSERT`: authenticated; `UPDATE` (resolve): `custodian` & `admin` |
| `public.chat_messages` | `id` (`UUID`) | `booking_id -> bookings(id)` (`SET NULL`), `room_id -> lab_rooms(id)`, `student_id -> profiles(id)`, `sender_id -> profiles(id)` (`CASCADE`) | `ticket_id` (`UUID` thread group), `ticket_topic`, `ticket_title`, `station_number`, `sender_role`, `message`, `is_resolved`, `resolved_at`, `resolved_by_name` | `SELECT`/`UPDATE`: thread owner (`student_id = auth.uid()`) or `custodian`/`admin`; `INSERT`: `sender_id = auth.uid()` |
| `public.audit_logs` | `id` (`UUID`) | `actor_id REFERENCES profiles(id) ON DELETE SET NULL` | `actor_name`, `actor_role`, `action`, `details`, `created_at` | `SELECT`: `custodian` & `admin`; `INSERT`: authenticated |

### Database Triggers, Atomic RPCs & Scheduled `pg_cron` Job
- **`public.handle_new_user()` (`AFTER INSERT ON auth.users`):** Automatically creates a `public.profiles` row on registration and enforces `role = 'student'` so self-registered users cannot escalate privileges.
- **`public.guard_profile_updates()`, `public.guard_pc_station_updates()`, `public.guard_booking_updates()` (`BEFORE UPDATE` triggers):** Enforce strict column-level RBAC and state-transition invariants (blocking non-admin role/strike tampering, protecting the last System Administrator from accidental self-demotion, preventing students from editing PC hardware specs, and restricting student booking updates to cancelling their own `'reserved'` bookings).
- **`public.resolve_student_email_by_id(p_student_id TEXT)`:** `SECURITY DEFINER` lookup (validated against `^\d{6}$`) allowing students to sign in or request a password reset code using their 6-digit Student ID before authentication.
- **`public.reserve_pc_station(...)`:** Atomic `FOR UPDATE` reservation transaction + partial unique indexes (`idx_bookings_one_active_per_station`, `idx_bookings_one_active_per_student`) guaranteeing zero double-bookings under concurrent requests.
- **`public.expire_single_ghost_slot(p_booking_id UUID, p_force BOOLEAN)` & `public.release_expired_ghost_slots()`:** Idempotent `FOR UPDATE` stored procedures + an active **1-minute `pg_cron` background schedule (`labslot-release-expired-ghost-slots`)** that automatically cancels unclaimed reservations past their 10-minute `grace_period_deadline`, restores the PC to `available` (unless defective), increments `strike_count` once, and suspends accounts reaching `3` strikes 24/7.

---

## 3. Backend Setup & Running the Application

> **Credential Safety:** No Supabase URLs, API keys, or user passwords are stored in tracked source files. Supply credentials locally through `.env` (excluded by `.gitignore`) using Flutter's built-in `--dart-define-from-file=.env`.

### Step 1: Configure Supabase Backend
1. Create a Supabase project at [supabase.com](https://supabase.com).
2. In the Supabase Dashboard **SQL Editor**, run [`supabase/schema.sql`](supabase/schema.sql) to create all 7 tables, indexes, RLS policies, auth trigger, Realtime publication entries, and RPC functions. *(Optionally inspect [`supabase/seed.sql`](supabase/seed.sql) for sample room SQL, or add rooms directly from the Admin **Lab Inventory** tab).*
3. In **Authentication → Emails → Templates → Reset password**, include `{{ .Token }}` in the subject/body (and optionally enable **Gmail Custom SMTP** under `SMTP Settings`) so users receive a 6-digit OTP verification code directly in their Gmail inbox.

### Step 2: Create Local `.env` File
Copy [`.env.example`](.env.example) to `.env` in the project root and paste your project's URL and publishable anon key from **Supabase Project Settings → API**:

```dotenv
SUPABASE_URL=https://your-project-id.supabase.co
SUPABASE_ANON_KEY=your-public-anon-key
```

### Step 3: Install Dependencies & Run
```bash
flutter pub get

# Run on Android / Emulator / Desktop / Chrome with .env injected:
flutter run --dart-define-from-file=.env
flutter run -d chrome --dart-define-from-file=.env

# Build release artifacts:
flutter build apk --release --dart-define-from-file=.env
flutter build web --release --dart-define-from-file=.env
```
*(If launching from VS Code, `.vscode/launch.json` is pre-configured to pass `--dart-define-from-file=.env` automatically).*

---

## 4. Screen-to-Backend Mapping & Completed Functions

All implemented screens are **live-connected** to Supabase Auth, PostgreSQL, RPCs, and Realtime WebSockets through `LabSlotRepository`:

| Portal / Screen | Completed User & Business Functions | Connected Backend Target (`LabSlotRepository`) |
| :--- | :--- | :--- |
| **Login & Create Account** (`login_screen.dart`) | Email or 6-digit Student ID sign-in; student registration with optional 6-digit ID, course, and live password-match validation; role-based portal routing | `resolve_student_email_by_id` RPC, `auth.signInWithPassword`, `auth.signUp`, `on_auth_user_created` trigger, `profiles` |
| **Forgot & Set New Password** (`login_screen.dart`, `reset_password_screen.dart`) | 2-step in-app OTP recovery code request by email or 6-digit Student ID (60s resend cooldown), code verification, and password update | `resolve_student_email_by_id` RPC, `auth.resetPasswordForEmail`, `auth.verifyOTP` (`OtpType.recovery`), `auth.updateUser` |
| **Student – Labs Tab** (`student_labs_tab.dart`) | Global search, open-room Bento KPI cards, interactive floor seat-map modal, room selector, software/32GB RAM/status tabs, atomic 1–2 hr slot booking, defect reporting, and upcoming/recent activity cards | `lab_rooms` (`SELECT`), `pc_stations` (`SELECT`/`UPDATE`), `reserve_pc_station` RPC, `maintenance_tickets` (`INSERT`), `audit_logs` (`INSERT`), Realtime channel |
| **Student – Bookings Tab** (`student_pass_and_chat_tabs.dart`) | Scannable QR pass (`LS-XXXX-PCXX`), live 10-minute grace countdown, penalty-free cancellation, idempotent no-show expiry (+1 strike), and personal booking history | `bookings` (`SELECT`/`UPDATE`), `pc_stations` (`UPDATE`), `expire_single_ghost_slot` & `release_expired_ghost_slots` RPCs |
| **Student – Support Tab** (`student_pass_and_chat_tabs.dart`) | Categorized support ticket creation (5 topics, quick titles, auto-attached booked PC), Active/History views, unread badges, live replies, and ticket reopen | `chat_messages` (`SELECT`/`INSERT`/`UPDATE`), `audit_logs` (`INSERT`), `LocalPreferencesRepository` (`SharedPreferences`) |
| **Profile Tab – All Roles** (`profile_tab.dart`) | Role-tailored profiles: Student personal editing + 30-min reminders + fair-use standing; Custodian Emerald-Teal staff card (`VERIFIED STAFF`, Staff ID, Department, Work assignment, check-in alerts); Admin Violet governance card (`SYSTEM ADMINISTRATOR`, Administrative scope, permission chips, protected overview) | `profiles` (`UPDATE`), `resolve_student_email_by_id` RPC, `auth.updateUser`, `audit_logs` (`INSERT`), `LocalPreferencesRepository` |
| **Custodian – Check-in & QR Scanner** (`custodian_desk_tab.dart`, `qr_pass_scanner_page.dart`) | Global search, shift hero, 3-column KPI strip, Pending/Seated queues with live `OVERSTAY` alerts, pass inspection modal, camera QR scanner for both one-tap check-in and fast check-out | `bookings` (`SELECT`/`UPDATE` `check_in_time` & `check_out_time`), `pc_stations` (`UPDATE`), `audit_logs` (`INSERT`) |
| **Custodian – Maintenance & Inbox** (`custodian_operations_tabs.dart`) | Rooms & maintenance with 2-column KPIs, 3-button room toggles (`Open Lab`, `Class`, `Closed`) + custom notes, priority maintenance queue & repair resolution; Help inbox with topic filters, Active/History views & `Flag PC` escalation | `lab_rooms` (`UPDATE`), `bookings` (`UPDATE`), `pc_stations` (`UPDATE`), `maintenance_tickets` (`INSERT`/`UPDATE`), `chat_messages` (`INSERT`/`UPDATE`), `audit_logs` (`INSERT`) |
| **Admin – Inventory & Users** (`admin_inventory_and_roles_tabs.dart`) | Campus resources KPIs, Flagged PC resolution, `+ Add lab` sheet, status-filtered room cards, 2-column workstation grid & PC Profiler (CPU, 16/32/64 GB RAM, GPU, software tags), RBAC role management, `+ Invite`, and student strike controls | `lab_rooms` (`INSERT`/`UPDATE`/`DELETE`), `pc_stations` (`INSERT`/`UPDATE`/`DELETE`), `maintenance_tickets` (`UPDATE`), `profiles` (`UPDATE`), `audit_logs` (`INSERT`) |
| **Admin – Reports Tab** (`admin_reports_tab.dart`) | Analytics & reports with room/date scope, 2x2 KPIs (Completed sessions, Utilization rate, Mean repair time, Ghost-slots released), percentage Software demand bars, Recent system audit logs, and A4 PDF / CSV export | Aggregated from live `bookings`, `lab_rooms`, `pc_stations`, `maintenance_tickets`, `audit_logs`; logs `REPORT_EXPORTED_PDF` / `REPORT_EXPORTED_CSV` |

### Connected Live Behavior vs. Demo / Test Behavior
- **In-App Evaluation Helper (`Simulate Grace Expiry (+1 Strike)`):** Displayed on a pending Student Booking Pass so evaluators can trigger and verify the live database ghost-slot release and 3-strike suspension workflow immediately during demonstrations without waiting 10 full minutes. In normal operation, expiry runs automatically via the 10-minute countdown timer and the `release_expired_ghost_slots()` PostgreSQL RPC.
- **Offline Automated Test Fallback:** When `SUPABASE_URL` and `SUPABASE_ANON_KEY` are omitted (such as during `flutter test`), `LabSlotRepository.isLiveConnected` evaluates to `false` and `LabSlotController` executes against an isolated, zero-seed in-memory store so unit and widget tests run deterministically offline.

---

## 5. Pending Work & Future Enhancements

- **Push Notifications:** Add background push notifications (FCM) to warn students 2 minutes before their 10-minute check-in grace period expires and alert them to custodian ticket replies when the app is backgrounded.
- **Defect Photo Attachments:** Allow optional camera photo uploads via Supabase Storage when submitting hardware defect reports.
- **Advance Future-Date Slot Scheduling:** Extend immediate 1-to-2-hour open-lab slot reservations to support future-day calendar time-block booking.

---

## 6. Quality Checks & Automated Tests

```bash
flutter analyze
flutter test
```
