---
title: KumpulanHook v1 MVP — Paid Hook Library
type: feat
status: active
date: 2026-04-23
origin: docs/PRD.md
---

# KumpulanHook v1 MVP — Paid Hook Library

## Overview

Build greenfield Rails 8 web app untuk jualan kumpulan hook content creator. Flow: user register → login → bayar Rp 25.000 via Mayar → webhook aktifkan akun → akses library searchable. Deploy via Kamal 2 ke VPS existing pada subdomain `kumpulanhook.belajarcodex.com`. Konten statis di-seed dari `db/seeds/hooks.json` (source: `/Users/Shared/BelajarGPT VibeCoding/hooks.json`).

**Scale:** 345 hook, 7 kategori (Edukasi 105, Tantangan 54, Storytelling 50, Jualan 46, Emosi 33, Motivasi 32, Humor 25), 3 usage examples per hook (~1,035 examples total). Tiap hook punya `hook_formula` (template dengan `[Variable]`), `description`, `usage_examples`, `position`, `published`, `reference_url`.

Stack: Rails 8 vanilla + Hotwire (Turbo + Stimulus) + SQLite + Tailwind CSS 4 + Mayar + Kamal. No email provider di v1 — authentication pakai Rails 8 built-in generator, payment activation murni lewat webhook.

---

## Problem Frame

Content creator TikTok/Reels stuck di opening video — retention rendah karena hook generik. Mereka butuh swipe file praktis yang bisa di-copy-paste, bukan course. Segmen: umur 18-30, niche campur, willingness-to-pay Rp 20-50rb untuk produk yang solve masalah langsung. (Lihat origin: `docs/PRD.md` §1-3.)

Dari sisi teknis: produk ini ringan secara data tapi butuh payment flow yang bulletproof — satu bug "user udah bayar tapi ga bisa akses" = chargeback + reputasi rusak. Fokus planning: idempotent webhook, access control tight, minimal friction di path register→paywall→library.

---

## Requirements Trace

- R1. User bisa register dengan email + password (origin: PRD §5.2)
- R2. User bisa login / logout, session persisted (origin: PRD §5.3)
- R3. Landing page public menampilkan 5 preview hook + CTA daftar (origin: PRD §5.1, §9)
- R4. User login yang belum bayar di-redirect ke paywall saat coba akses library (origin: PRD §5.8)
- R5. User bisa initiate Mayar checkout untuk Rp 25.000 (origin: PRD §5.6)
- R6. Mayar webhook aktifkan akun (set `paid_at`) dengan idempotent handling (origin: PRD §5.7)
- R7. User paid bisa browse semua hook, filter by kategori, search by keyword (origin: PRD §5.10)
- R8. User paid bisa copy hook ke clipboard dengan 1 klik (origin: PRD §5.11)
- R9. Mobile-first responsive (Lighthouse ≥ 90) (origin: PRD §5.12, §8)
- R10. Deploy ke `kumpulanhook.belajarcodex.com` via Kamal (origin: PRD Technical decisions)

---

## Scope Boundaries

- No email provider / transactional email (welcome, receipt, set-password)
- No password reset flow (lupa password = DM owner manual)
- No admin panel / CMS (konten statis dari JSON)
- No content updates setelah launch
- No subscription / recurring billing (strictly one-time)
- No multi-tier pricing (satu harga)
- No refund otomatis
- No OAuth / social login
- No native mobile app
- No multi-bahasa
- No affiliate / review / rating
- No template fill-in-the-blank (plain text hook saja)

### Deferred to Follow-Up Work

- Password reset via email: tunggu email provider di-setup di v2
- Bookmark / favorite hook: v2 (butuh join table `favorites`)
- Dark mode toggle: v2 polish

---

## Context & Research

### Plugins & Skills (authoritative patterns)

Semua pattern di bawah tersedia via plugin `dhh-vibecoding` — gunakan skill terkait saat implementasi unit yang sesuai:

- `dhh-vibecoding:rails-conventions` — DHH-style controllers/models/views, REST discipline
- `dhh-vibecoding:schema-design-flow` — Socratic check sebelum nulis migration (U2, U3)
- `dhh-vibecoding:auth-setup` — `bin/rails generate authentication` + Current attributes (U2)
- `dhh-vibecoding:tailwind-patterns` — utility classes, responsive, form styling (U4, U5, U6)
- `dhh-vibecoding:stimulus-controllers` — copy-to-clipboard controller (U4)
- `dhh-vibecoding:mayar-payment-integration` — checkout create + webhook signature (U7, U8)
- `dhh-vibecoding:solid-suite-config` — Solid Queue default (untuk async jika dibutuhkan)
- `dhh-vibecoding:kamal-deployment` — deploy.yml, secrets, kamal-proxy (U9)
- `dhh-vibecoding:vps-provisioning` — multi-app subdomain routing di single VPS (U9)
- `dhh-vibecoding:rails-debug-helper` — pre-flight checks sebelum deploy (U9)

### Institutional Learnings

- Greenfield project, belum ada `docs/solutions/` — no prior learnings

### External References

- PRD origin: `docs/PRD.md`
- Mayar docs (dicek pas implementasi via skill): endpoint checkout create, webhook signature header

---

## Key Technical Decisions

- **Framework dasar:** Rails 8 vanilla, Hotwire default, Propshaft assets, Tailwind CSS 4 via `tailwindcss-rails` gem. Alasan: minim build tool, sesuai DHH vibecoding philosophy, plugin skill cover semua pattern.
- **Database:** SQLite dengan Solid Queue/Cache/Cable (default Rails 8). Alasan: ≤500 hook + ≤300 paid user target, SQLite lebih dari cukup, zero ops.
- **Auth:** Rails 8 `bin/rails generate authentication` (has_secure_password, Session model, Current attributes, before_action :require_authentication). Alasan: built-in, battle-tested, no gem.
- **Registration:** Custom `RegistrationsController` (auth generator TIDAK menyertakan signup flow by default — hanya login/logout). Register harus auto-login via `start_new_session_for user`.
- **Payment identity:** User punya kolom `paid_at:datetime` (nullable) + `mayar_transaction_id:string` (unique index). Status "paid" = `paid_at.present?`. Simple boolean-via-timestamp, no state machine.
- **Webhook idempotency:** unique index di `users.mayar_transaction_id`. Handler pakai `rescue ActiveRecord::RecordNotUnique → return 200`. Alasan: bulletproof, zero race condition, no extra table.
- **Search:** SQLite `WHERE hook_formula LIKE :q OR description LIKE :q COLLATE NOCASE`. Alasan: 345 hook, search di formula + description paling relevan, ga perlu FTS5. `usage_examples` tidak di-search (JSON column, querying nested content overkill).
- **Usage examples storage:** JSON column `usage_examples` di Hook (SQLite native JSON support via `text` + serialize, atau Rails 8 `:json` type). Alasan: read-only display, 3 entries consistent, key structure varies per hook (e.g., `{nama_brand, produk, harga}` vs `{kebiasaan_aneh, alasan_absurd}`), normalisasi ke tabel terpisah overkill buat use case ini.
- **Copy semantics:** Stimulus copy button HANYA di `hook_formula` (template). `usage_examples` tampil sebagai inspirasi visual tapi TIDAK ada copy button — user diharapkan copy formula lalu fill-in manual di script mereka.
- **Access control:** `HooksController before_action :require_paid` yang redirect ke dashboard paywall kalau `current_user.paid_at.blank?`. Concern dipakai hanya oleh satu controller di v1 — keep flat, no abstraction.
- **Preview hooks di landing:** static — hard-coded 5 hook terbaik di partial `home/_preview.html.erb`, BUKAN query database. Alasan: landing public, ga perlu DB query, cache-friendly, curator control.
- **Stimulus copy controller:** `navigator.clipboard.writeText(text)`, toggle class "copied" selama 1.5s untuk visual feedback.
- **Deploy:** Kamal 2 ke VPS existing (shared dengan app lain di `belajarcodex.com`). Subdomain routing via Kamal Proxy. Kalau VPS belum ada proxy, lean ke `vps-provisioning` skill.
- **No email provider:** Action Mailer di-disable (mailer config default smoke-tested aja). Kalau lupa password, user DM owner.

---

## Open Questions

### Resolved During Planning

- Domain: `kumpulanhook.belajarcodex.com` (subdomain, bukan apex)
- Email provider: tidak ada di v1
- Styling: Tailwind CSS 4
- Search: simple LIKE (bukan FTS) pada `hook_formula` + `description`
- Copy: hanya pada `hook_formula`, examples display-only
- Preview strategy: 5 hook static di landing (formula + 1 example per card)
- Webhook idempotency: unique constraint di `mayar_transaction_id`
- **JSON seed structure:** confirmed — 345 hook, 7 kategori, tiap entry: `{category, hook_formula, description, usage_examples[3], reference_url, position, published}`. Source file: `/Users/Shared/BelajarGPT VibeCoding/hooks.json` (salin ke `db/seeds/hooks.json` saat U3).
- **VPS setup:** existing VPS di `belajarcodex.com` sudah punya Kamal Proxy running untuk app lain. U9 hanya perlu register service baru, tidak perlu provisioning dari nol.
- **Mayar account:** sudah ada. Pre-U7: generate API key + webhook secret di dashboard Mayar (user action, not code).

### Deferred to Implementation

- Mayar API endpoint path & request body shape: pakai plugin skill `mayar-payment-integration` sebagai authoritative source.
- Webhook signature header name & HMAC algorithm: verify via Mayar docs saat U8.
- Apakah perlu DOCKER-USER iptables rule kalau pakai Cloudflare-only ingress: assess saat U9 (mayoritas app `belajarcodex.com` mungkin sudah pakai Cloudflare, follow existing pattern).
- Mayar sandbox vs production key separation strategy: resolve saat U7 implementation.

---

## Output Structure

Greenfield — ini shape yang diharapkan setelah semua 9 unit selesai:

    kumpulanhook/
    ├── Dockerfile                              # U9
    ├── Gemfile
    ├── config/
    │   ├── deploy.yml                          # U9
    │   ├── routes.rb
    │   └── credentials/production.yml.enc      # U8, U9
    ├── .kamal/secrets                          # U9
    ├── app/
    │   ├── controllers/
    │   │   ├── application_controller.rb
    │   │   ├── home_controller.rb              # U6 (landing)
    │   │   ├── dashboard_controller.rb         # U5 (paywall)
    │   │   ├── hooks_controller.rb             # U4 (library)
    │   │   ├── registrations_controller.rb    # U2
    │   │   ├── sessions_controller.rb          # U2 (from generator)
    │   │   ├── checkouts_controller.rb         # U7
    │   │   └── webhooks/
    │   │       └── mayar_controller.rb         # U8
    │   ├── models/
    │   │   ├── user.rb                         # U2
    │   │   ├── session.rb                      # U2 (from generator)
    │   │   ├── category.rb                     # U3
    │   │   └── hook.rb                         # U3
    │   ├── views/
    │   │   ├── layouts/application.html.erb    # U1
    │   │   ├── home/show.html.erb              # U6
    │   │   ├── home/_preview.html.erb          # U6 (5 static hooks)
    │   │   ├── dashboard/show.html.erb         # U5
    │   │   ├── hooks/index.html.erb            # U4
    │   │   ├── registrations/new.html.erb      # U2
    │   │   └── sessions/new.html.erb           # U2
    │   ├── javascript/controllers/
    │   │   └── clipboard_controller.js         # U4
    │   └── services/
    │       └── mayar_client.rb                 # U7
    ├── db/
    │   ├── migrate/                            # U2, U3
    │   ├── seeds.rb                            # U3
    │   └── seeds/hooks.json                    # U3 (source data)
    └── test/ (or spec/)
        ├── models/
        ├── controllers/
        └── system/

---

## Implementation Units

- [ ] U1. **Rails 8 scaffold + Tailwind 4 + base layout**

**Goal:** Boot Rails 8 app dengan Tailwind 4 wired up, root route placeholder, base layout mobile-first.

**Requirements:** R9

**Dependencies:** None

**Files:**
- Create: `Gemfile`, `config/routes.rb`, `app/views/layouts/application.html.erb`, `app/assets/stylesheets/application.tailwind.css`, `app/controllers/home_controller.rb`
- Test: `test/system/home_test.rb`

**Approach:**
- `rails new kumpulanhook --css=tailwind --database=sqlite3`
- Root route `root "home#show"` returns minimal "Hello KumpulanHook" page (landing page real ada di U6)
- Base layout: `<html>`, meta viewport, Tailwind loaded, minimal `<header>` dengan brand
- Mobile-first `max-w-screen-sm` container default

**Patterns to follow:**
- `dhh-vibecoding:rails-conventions` (file layout, naming)
- `dhh-vibecoding:tailwind-patterns` (utility-first styling, responsive breakpoints)

**Test scenarios:**
- Happy path: GET `/` returns 200 and body contains brand string "KumpulanHook"
- Integration: CSS Tailwind ter-compile dan class `text-lg` benar-benar apply (visual check via system test screenshot atau `page.has_css?`)

**Verification:**
- `bin/rails server` → visit `/` → landing placeholder render dengan Tailwind styles
- Mobile viewport (DevTools) → layout responsive

---

- [ ] U2. **Authentication (Rails 8 generator) + User payment fields + registration**

**Goal:** Full auth flow — register (custom), login, logout — dengan User model yang include `paid_at` dan `mayar_transaction_id` unique.

**Requirements:** R1, R2

**Dependencies:** U1

**Files:**
- Create: `db/migrate/*_create_users.rb` (from generator), `db/migrate/*_create_sessions.rb` (from generator), `db/migrate/*_add_payment_fields_to_users.rb`, `app/controllers/registrations_controller.rb`, `app/views/registrations/new.html.erb`
- Modify: `app/models/user.rb`, `config/routes.rb`, `app/controllers/application_controller.rb`
- Test: `test/models/user_test.rb`, `test/system/registration_test.rb`, `test/system/session_test.rb`

**Approach:**
- Jalankan `bin/rails generate authentication` → menghasilkan User, Session, SessionsController, PasswordsController (ignore — no email), Current model
- Tambah migration `add_payment_fields_to_users`: `paid_at:datetime`, `mayar_transaction_id:string`, index unique pada `mayar_transaction_id`
- Tulis `RegistrationsController#new` + `#create` (generator tidak menyediakannya) — create user, then `start_new_session_for(user)` untuk auto-login
- Routes: `resource :registration, only: [:new, :create]`, `resource :session, only: [:new, :create, :destroy]`
- User model: email format validation, password minimum length 8, normalize email lowercase

**Patterns to follow:**
- `dhh-vibecoding:auth-setup` (full Rails 8 auth walkthrough termasuk registration controller)
- `dhh-vibecoding:schema-design-flow` (Socratic check pada User fields sebelum migrate)

**Test scenarios:**
- Happy path: POST `/registration` dengan valid email+password → user created, session started, redirect ke dashboard
- Edge case: register dengan email existing → validation error, tetap di form, no user duplicate
- Edge case: register dengan password < 8 chars → validation error
- Happy path: POST `/session` dengan credential valid → session created, redirect ke dashboard
- Error path: POST `/session` dengan password salah → flash error, tetap di login form
- Happy path: DELETE `/session` → session destroyed, redirect ke home
- Edge case: User model validation — `mayar_transaction_id` unique di database level (dua user dengan tx_id sama → `ActiveRecord::RecordNotUnique`)

**Verification:**
- Register via form → auto-login → land di authenticated dashboard
- Logout → redirect ke home
- Database: `User.where(email:).count` = 1, `paid_at` nil by default

---

- [ ] U3. **Hook + Category models + JSON seed**

**Goal:** Data model untuk hook library (rich schema: formula + description + usage_examples + metadata), seed idempotent dari `db/seeds/hooks.json`.

**Requirements:** R7

**Dependencies:** U2 (butuh DB setup)

**Files:**
- Create: `db/migrate/*_create_categories.rb`, `db/migrate/*_create_hooks.rb`, `app/models/category.rb`, `app/models/hook.rb`, `db/seeds.rb`, `db/seeds/hooks.json` (copy dari `/Users/Shared/BelajarGPT VibeCoding/hooks.json`)
- Test: `test/models/category_test.rb`, `test/models/hook_test.rb`, `test/unit/seed_test.rb`

**Approach:**
- **`Category` schema:** `name:string` (unique index, not null), `slug:string` (unique index, derived via `parameterize`). Relationship: `has_many :hooks, -> { order(:position) }, dependent: :destroy`. Validations: `validates :name, presence: true, uniqueness: true`.
- **`Hook` schema:** 
  - `hook_formula:text` (not null) — template dengan `[Variable]` placeholders
  - `description:text` — kapan dipakai
  - `usage_examples` — JSON column (Rails 8 syntax: `t.json :usage_examples`, fallback `t.text + serialize :usage_examples, coder: JSON` kalau SQLite version lama). Berisi array of hash, tiap hash key-nya bervariasi per hook.
  - `position:integer` — ordering dalam kategori
  - `published:boolean` (default true) — filter flag
  - `reference_url:string` — optional, bisa kosong
  - `category_id:bigint` (FK, index, not null)
  - Relationship: `belongs_to :category`
  - Scope: `scope :published, -> { where(published: true) }`
- **Seeder logic (`db/seeds.rb`):**
  1. Baca `Rails.root.join("db/seeds/hooks.json")`, parse sebagai array
  2. Iterate entries. Untuk tiap entry:
     - `category = Category.find_or_create_by!(name: entry["category"]) { |c| c.slug = entry["category"].parameterize }`
     - `Hook.find_or_create_by!(hook_formula: entry["hook_formula"]) do |h| h.description = ...; h.usage_examples = entry["usage_examples"]; h.position = entry["position"]; h.published = entry["published"]; h.reference_url = entry["reference_url"]; h.category = category end`
  3. Idempotent: jalankan 2x → count stabil
- **Execution note:** `Hook.find_or_create_by!` by `hook_formula` asumsi formula unique across file. Verify dengan `bin/rails runner 'puts JSON.parse(File.read("db/seeds/hooks.json")).map { _1["hook_formula"] }.tally.select { _2 > 1 }'` sebelum run — kalau ada duplicate, pakai `(hook_formula, category_id)` sebagai composite key untuk find_or_create_by.

**Patterns to follow:**
- `dhh-vibecoding:schema-design-flow` (Socratic check on each field)
- `dhh-vibecoding:rails-conventions` (model file style, scope naming, default_scope avoidance)

**Test scenarios:**
- Happy path: `Hook.create!(hook_formula: "x", category: c, usage_examples: [{a: 1}])` sukses
- Happy path: `Hook.find(id).usage_examples` returns Array (bukan String JSON) — serialization roundtrip works
- Edge case: `Hook.create(hook_formula: nil)` → invalid (presence validation)
- Edge case: `Hook.create!(hook_formula: "x", category: c, usage_examples: [])` sukses — empty array valid
- Edge case: `Category.create!(name: "same")` dua kali → kedua gagal (unique)
- Edge case: Hook `published` default true (kalau migration set default)
- Integration (seed idempotency): `load 'db/seeds.rb'` × 2 → `Hook.count` dan `Category.count` konstan di 345 dan 7
- Integration: semua 345 hook ter-seed dengan `category` valid (tidak ada orphan)
- Edge case: JSON entry dengan `reference_url: ""` → Hook.reference_url stored as empty string atau nil (consistent, not error)

**Verification:**
- `bin/rails db:seed` sukses tanpa error
- `Hook.count` == 345
- `Category.count` == 7
- `Category.find_by(name: "Edukasi").hooks.count` == 105
- `Hook.first.usage_examples` → Array of Hash dengan 3 entry
- Rerun `bin/rails db:seed` → counts unchanged, no duplicate error

---

- [ ] U4. **Hook library page: index, filter, search, copy-to-clipboard**

**Goal:** Page `/hooks` yang menampilkan 345 hook (formula + description + 3 examples + kategori), filter by 7 kategori, search by formula/description, copy button HANYA di formula.

**Requirements:** R7, R8, R9

**Dependencies:** U2, U3

**Files:**
- Create: `app/controllers/hooks_controller.rb`, `app/views/hooks/index.html.erb`, `app/views/hooks/_card.html.erb`, `app/javascript/controllers/clipboard_controller.js`
- Modify: `config/routes.rb`
- Test: `test/controllers/hooks_controller_test.rb`, `test/system/hook_library_test.rb`

**Approach:**
- `resources :hooks, only: [:index]` di routes
- `HooksController#index`: 
  - `@categories = Category.order(:name)` (untuk chip list)
  - `@hooks = Hook.published.includes(:category).order(:position)`
  - Filter: `params[:category_id].present?` → `@hooks = @hooks.where(category_id: params[:category_id])`
  - Search: `params[:q].present?` → `@hooks = @hooks.where("hook_formula LIKE :q OR description LIKE :q COLLATE NOCASE", q: "%#{params[:q]}%")` (prepared statement aman dari SQL injection)
- **View struktur card** (`_card.html.erb`):
  1. Kategori badge (top-right, colored per kategori)
  2. **Hook formula** — big, bold, copyable — with copy button (Stimulus target)
  3. Description — italic subtitle
  4. "Contoh penggunaan:" heading kecil
  5. 3 usage_examples sebagai list — di-render dengan format `key-value` inline (karena keys vary per hook). Display only, no copy button.
- Grid layout: 1 col mobile, 2 cols md+, masonry optional. Sticky search bar di atas, horizontal scroll chips kategori di bawahnya.
- **Stimulus `clipboard_controller.js`:** target `source`, action `click->clipboard#copy`. Implementasi: `await navigator.clipboard.writeText(this.sourceTarget.textContent.trim())`, toggle class `.copied` + swap button text "Copy" → "Copied!" selama 1.5s.
- Access control: `before_action :require_authentication` (dari auth generator) + `before_action :require_paid` (ditambahkan di U5).
- **Example rendering helper:** view helper `format_example(example_hash)` yang mengubah `{nama_brand: "X", produk: "Y"}` menjadi readable string atau bullet list. Simplest: iterate `example.each { |k, v| ... }` jadi `<strong>k</strong>: v`.

**Patterns to follow:**
- `dhh-vibecoding:tailwind-patterns` (grid layout, responsive, card components)
- `dhh-vibecoding:stimulus-controllers` (controller naming, data-action syntax)

**Test scenarios:**
- Happy path (controller): GET `/hooks` sebagai paid user → 200, assigns `@hooks` dengan 345 hook, ordered by position
- Happy path (controller): GET `/hooks?category_id=1` → hanya hook dari kategori tersebut (Edukasi → 105 hook)
- Happy path (controller): GET `/hooks?q=jualan` → hook dengan match di `hook_formula` atau `description`
- Happy path: search case-insensitive — `?q=JUALAN` == `?q=jualan`
- Edge case: `q=` kosong → return semua published hook (tidak error)
- Edge case: `q` dengan char SQL (`'`, `%`) → di-escape via prepared statement, tidak SQL injection
- Edge case: `category_id` invalid (9999) → return empty, bukan 500
- Edge case: Hook dengan `published: false` TIDAK muncul di index
- Covers R4. Error path (akan aktif di U5): GET `/hooks` sebagai user unpaid → redirect ke dashboard
- Integration (view): card merender formula, description, 3 usage examples (iterasi key-value)
- Integration (system): paid user visits `/hooks` → klik tombol Copy di formula → clipboard contains hook_formula text (verify via `page.evaluate_async_script` atau inspect button state swap ke "Copied!") → Copy button di usage_examples TIDAK ada

**Verification:**
- Login sebagai paid user → visit `/hooks` → lihat 345 hook dengan filter 7 kategori + search
- Klik Copy di salah satu formula → paste di text editor → teks persis match `hook_formula` field
- Usage examples rendered tapi tidak ada copy button di atasnya
- Mobile viewport → 1 col layout, search bar sticky, chips scrollable

---

- [ ] U5. **Dashboard paywall + access control**

**Goal:** User authenticated yang belum bayar landing di dashboard paywall dengan CTA "Bayar Rp 25rb". User paid auto-redirect ke `/hooks`. `HooksController` gate via `require_paid`.

**Requirements:** R4

**Dependencies:** U2, U4

**Files:**
- Create: `app/controllers/dashboard_controller.rb`, `app/views/dashboard/show.html.erb`
- Modify: `app/controllers/application_controller.rb` (helper `require_paid`), `app/controllers/hooks_controller.rb` (tambah `before_action :require_paid`), `config/routes.rb` (authenticated root logic)

**Approach:**
- `DashboardController#show`: kalau `Current.user.paid_at.present?` → `redirect_to hooks_path`, else render paywall
- View `dashboard/show`: headline "Satu langkah lagi", subcopy, tombol CTA besar `button_to "Bayar Rp 25.000", checkout_path, method: :post`
- `ApplicationController#require_paid`: `redirect_to dashboard_path unless Current.user&.paid_at`
- Routes: `root "home#show"` tetap, tapi kalau authenticated → handled lewat `HomeController#show` yang redirect ke dashboard. Authenticated users ga pernah lihat landing lagi.

**Patterns to follow:**
- `dhh-vibecoding:auth-setup` (Current attributes pattern, before_action discipline)
- `dhh-vibecoding:rails-conventions` (skinny controller, decision logic ada di ApplicationController concern/helper)

**Test scenarios:**
- Happy path: unpaid user GET `/dashboard` → 200, render paywall dengan CTA
- Happy path: paid user GET `/dashboard` → redirect ke `/hooks`
- Error path: unauthenticated user GET `/dashboard` → redirect ke `/session/new` (auth generator default)
- Covers R4. unpaid user GET `/hooks` → redirect ke `/dashboard` (not 403)
- Integration (system): register baru → auto-login → landing di `/dashboard` dengan paywall visible

**Verification:**
- Register → lihat paywall dengan CTA
- Set `paid_at` manual via console → refresh → redirect ke `/hooks`
- Unset `paid_at` → try access `/hooks` → redirect ke `/dashboard`

---

- [ ] U6. **Landing page (public) + 5 hook preview + CTA**

**Goal:** `/` sebagai sales page untuk user unauthenticated, dengan headline, 5 preview hook static, list kategori, CTA register. Authenticated users di-redirect.

**Requirements:** R3, R9

**Dependencies:** U1, U2, U3

**Files:**
- Modify: `app/controllers/home_controller.rb`, `app/views/home/show.html.erb`
- Create: `app/views/home/_preview.html.erb`, `app/views/home/_categories.html.erb`
- Test: `test/system/landing_page_test.rb`

**Approach:**
- `HomeController#show`: kalau `Current.user.present?` → `redirect_to dashboard_path`. Else render landing.
- Landing struktur (mobile-first):
  1. Hero: brand + headline ("345 hook formula + 1,000+ contoh siap pakai") + subcopy ("Rp 25rb sekali bayar, akses selamanya") + CTA button "Daftar & Unlock Rp 25.000" → link ke `/registration/new`
  2. Partial `_preview.html.erb`: 5 hook card static (hard-coded di partial, BUKAN query DB — curator control + cacheable). 3 decent, 2 killer. Tiap card tampilkan: `hook_formula` + 1 usage_example + kategori (tanpa copy button — karena belum register).
  3. Partial `_categories.html.erb`: list 7 kategori dengan count (Edukasi 105, dst) sebagai social proof breadth
  4. Sticky CTA di bawah pas scroll mobile
- SEO: `<title>`, meta description, og tags (basic).
- Preview hooks HARD-CODED di partial (bukan query DB) — curator memilih 5 hook paling punchy dari JSON, masukin manual ke partial sebagai HTML. Alasan: cache-friendly, tidak bergantung DB, curator control atas first impression.

**Patterns to follow:**
- `dhh-vibecoding:tailwind-patterns` (landing page structure, CTA styling, hero + sections)
- `dhh-vibecoding:rails-conventions` (partial naming, thin controller)

**Test scenarios:**
- Happy path: unauthenticated GET `/` → 200, body contains headline, 5 preview hook text, CTA button linking ke `/registration/new`
- Happy path: authenticated user GET `/` → redirect ke `/dashboard`
- Edge case: akses `/` dengan 0 kategori di DB → section kategori empty state, tidak error
- Integration (system): Lighthouse mobile score ≥ 90 (assert via CI config atau manual check noted di verification)

**Verification:**
- Logout → visit `/` → lihat landing full dengan preview + CTA
- Click CTA → arrive di `/registration/new`
- DevTools mobile viewport → responsive, tombol CTA reachable
- Lighthouse mobile ≥ 90 (noted manual check)

---

- [ ] U7. **Mayar checkout initiation**

**Goal:** Authenticated unpaid user klik CTA paywall → backend create Mayar invoice untuk Rp 25.000 → redirect ke Mayar hosted checkout URL.

**Requirements:** R5

**Dependencies:** U5

**Files:**
- Create: `app/controllers/checkouts_controller.rb`, `app/services/mayar_client.rb`
- Modify: `config/routes.rb`, `config/credentials.yml.enc` (Mayar API key)
- Test: `test/controllers/checkouts_controller_test.rb`, `test/services/mayar_client_test.rb`

**Approach:**
- Route: `resource :checkout, only: [:create]` → `post "/checkout"`
- `CheckoutsController#create`: `before_action :require_authentication`. Kalau user sudah paid → redirect ke `/hooks`. Else call `MayarClient.create_invoice(email: Current.user.email, amount: 25_000, description: "KumpulanHook Lifetime Access", success_url: dashboard_url, webhook_url: webhooks_mayar_url)` → redirect ke `result.payment_url`.
- `MayarClient#create_invoice`: wrap Mayar API call via `Net::HTTP.post`. Baca API key dari `Rails.application.credentials.mayar[:api_key]`. Return value object `MayarInvoice(id:, payment_url:)`. Raise `MayarClient::Error` kalau API fail.
- Error handling di controller: rescue `MayarClient::Error` → `flash[:error] = "Gagal memulai pembayaran, coba lagi"`, redirect_back to paywall.

**Patterns to follow:**
- `dhh-vibecoding:mayar-payment-integration` (endpoint URL, request body shape, headers — authoritative)
- `dhh-vibecoding:rails-conventions` (service object di `app/services`, controllers skinny)

**Test scenarios:**
- Happy path: unpaid user POST `/checkout` → `MayarClient#create_invoice` di-call dengan email user & amount 25000 → redirect response 302 ke Mayar URL
- Edge case: paid user POST `/checkout` → redirect ke `/hooks`, Mayar tidak dihit
- Error path (controller): MayarClient raise `MayarClient::Error` → redirect ke `/dashboard` dengan flash error
- Error path (unauthenticated): POST `/checkout` tanpa session → redirect ke login
- Error path (service): Mayar API return non-200 → `MayarClient::Error` raised dengan body error
- Happy path (service, stubbed HTTP): `create_invoice` → return MayarInvoice dengan payment_url valid
- Edge case (service): Mayar API response JSON malformed → raise `MayarClient::Error`

**Verification:**
- Unpaid user login → klik CTA paywall → browser redirect ke Mayar checkout page (dengan email & amount prefilled)
- Mayar sandbox test transaction → checkout page render properly

---

- [ ] U8. **Mayar webhook handler + idempotency**

**Goal:** Receive POST dari Mayar saat payment success, verify signature, set `user.paid_at` + `mayar_transaction_id`. Idempotent: duplicate delivery tidak error & tidak duplicate state.

**Requirements:** R6

**Dependencies:** U2, U7

**Files:**
- Create: `app/controllers/webhooks/mayar_controller.rb`
- Modify: `config/routes.rb`, `config/credentials.yml.enc` (Mayar webhook secret)
- Test: `test/controllers/webhooks/mayar_controller_test.rb`

**Approach:**
- Route: `namespace :webhooks { resource :mayar, only: [:create], controller: "mayar" }` → `POST /webhooks/mayar`
- `Webhooks::MayarController`: skip `protect_from_forgery` (CSRF) + skip `require_authentication`. Verify HMAC signature dari header Mayar dengan webhook secret (gunakan `ActiveSupport::SecurityUtils.secure_compare`). Invalid signature → return 401.
- Parse payload: ambil `transaction_id`, `email`, `status`. Kalau `status != "paid"` → 200 (acknowledge, no-op).
- Find user by email. Kalau tidak ada → log warning + return 200 (jangan blok retry Mayar).
- Set `user.paid_at = Time.current, user.mayar_transaction_id = transaction_id` lewat `update!`. Rescue `ActiveRecord::RecordNotUnique` (dari unique index) → log "duplicate webhook processed" → return 200.
- Return 200 JSON `{ok: true}`.
- Execution note: start dengan failing integration test untuk signature verification sebelum implementasi — flow ini mudah salah.

**Patterns to follow:**
- `dhh-vibecoding:mayar-payment-integration` (signature header name, HMAC algorithm — authoritative)
- `dhh-vibecoding:rails-conventions` (namespace controller, skip_before_action discipline)

**Test scenarios:**
- Happy path: POST valid signature + payload paid → user.paid_at set, mayar_transaction_id set, 200 response
- Error path (security): POST dengan signature invalid → 401, user tidak ter-update
- Error path (security): POST tanpa signature header → 401
- Edge case (idempotency): POST 2x dengan transaction_id sama → first call set, second call → `RecordNotUnique` rescued → 200, user.paid_at TIDAK berubah dari value pertama
- Edge case (unknown user): POST dengan email yang tidak ada di DB → log warning, return 200 (no 500)
- Edge case (non-paid status): POST dengan status "pending" → 200, user.paid_at tetap nil
- Edge case (malformed body): POST dengan JSON invalid → return 400, no 500
- Integration: simulate Mayar retry flow — send 3x dalam 1 detik dengan tx_id sama → exactly 1 user update, semua return 200

**Verification:**
- Simulate via `curl` dengan valid signature + sample payload → user paid_at set
- Replay sama payload → log "duplicate", user unchanged
- Curl dengan signature wrong → 401

---

- [ ] U9. **Kamal deployment ke kumpulanhook.belajarcodex.com**

**Goal:** App di-deploy production via Kamal 2 ke subdomain. Secrets aman. SSL active. End-to-end flow (register, checkout, webhook) reachable dari internet.

**Requirements:** R10

**Dependencies:** U1-U8 (aplikasi lengkap baru deploy)

**Files:**
- Create: `config/deploy.yml`, `.kamal/secrets`, `Dockerfile` (Rails 8 default sudah ada, adjust kalau perlu)
- Modify: `config/environments/production.rb` (hosts, force_ssl), `config/credentials/production.yml.enc` (Mayar keys)
- Test: none (deploy-time verification)

**Approach:**
- **Pre-flight (user action):** SSH ke VPS existing, cek `docker ps | grep kamal-proxy` → confirm proxy running untuk app lain. Cek DNS: `kumpulanhook.belajarcodex.com` A/CNAME record harus point ke VPS IP (atau Cloudflare kalau ingress Cloudflare).
- `kamal init` → edit `deploy.yml`:
  - service: `kumpulanhook`
  - image: `belajarcodex/kumpulanhook`
  - servers: `web: [IP_VPS]` (sama dengan app lain di VPS)
  - proxy: `host: kumpulanhook.belajarcodex.com`, `ssl: true` (Let's Encrypt via kamal-proxy) ATAU follow pattern app lain kalau pakai Cloudflare-origin cert
  - registry: sesuaikan ke Docker Hub / GHCR (samakan dengan app lain biar kredensial registry konsisten)
  - env secrets: `RAILS_MASTER_KEY`, `MAYAR_API_KEY`, `MAYAR_WEBHOOK_SECRET`
- `.kamal/secrets`: baca dari `.env` atau 1Password CLI
- `production.rb`: `config.hosts << "kumpulanhook.belajarcodex.com"`, `config.force_ssl = true`
- Karena VPS sudah running kamal-proxy untuk app lain, `kamal setup` di-skip (proxy sudah up). Langsung `kamal deploy` cukup untuk app baru.
- Post-deploy tasks: 
  1. `kamal app exec 'bin/rails db:seed'` → populate 345 hook ke production DB
  2. Daftarkan webhook URL `https://kumpulanhook.belajarcodex.com/webhooks/mayar` di dashboard Mayar (production config)
  3. Smoke test: register user, klik CTA, sandbox transaction, verify flow end-to-end

**Patterns to follow:**
- `dhh-vibecoding:kamal-deployment` (deploy.yml structure, secrets, kamal-proxy)
- `dhh-vibecoding:vps-provisioning` (multi-app subdomain routing, DOCKER-USER kalau pakai Cloudflare)
- `dhh-vibecoding:rails-debug-helper` (pre-flight checks)

**Test scenarios:**
- Test expectation: none — this unit is deploy configuration with no application behavior to unit-test.

**Verification:**
- `kamal deploy` sukses tanpa error
- `curl https://kumpulanhook.belajarcodex.com/` → 200, landing page render
- Register user baru via prod URL → works
- Jalankan sandbox Mayar payment → webhook hit production → user.paid_at set (verify via `kamal app exec 'bin/rails runner "puts User.last.paid_at"'`)
- SSL cert valid (Let's Encrypt via kamal-proxy)
- App lain di `belajarcodex.com` subdomain tetap reachable (no routing conflict)

---

## System-Wide Impact

- **Interaction graph:**
  - `RegistrationsController#create` → `User.create!` → `start_new_session_for(user)` → redirect `/dashboard`
  - `CheckoutsController#create` → `MayarClient#create_invoice` → HTTP ke Mayar → redirect external
  - Mayar external → `Webhooks::MayarController#create` → `User#update!(paid_at:, mayar_transaction_id:)`
  - `HooksController#index` → `require_paid` → cek `Current.user.paid_at`
- **Error propagation:** Mayar API error → flash error di paywall (tidak crash). Webhook handler failure → 500 only pada unhandled exception; Mayar akan retry, idempotent handling catch duplicate. Unknown user di webhook → log + 200 (graceful).
- **State lifecycle risks:** User "checkout initiated tapi webhook tidak pernah arrive" → user stuck di paywall permanent. Mitigasi v1: manual handle via DM (acceptable untuk volume target). V2: dashboard admin untuk manual activate.
- **API surface parity:** N/A — no public API, single UI surface.
- **Integration coverage:** System test end-to-end (register → paywall CTA → mock MayarClient success → simulate webhook → access library) — harus ada sebagai integration test di test/system/end_to_end_test.rb (recommended, tapi boleh deferred ke post-deploy verification manual).
- **Unchanged invariants:** Greenfield, no prior invariants.

---

## Risks & Dependencies

| Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|
| Webhook signature format berbeda dari asumsi plugin skill | Med | High (user bayar tapi tidak ter-activate) | U8 execution note: implementasi test-first dengan payload signature valid dari Mayar sandbox sebelum prod. Verify via real sandbox transaction. |
| Mayar sandbox berbeda dari production (endpoint, field name) | Med | Med | Test di sandbox dulu, lalu swap credentials saat U9 deploy. Monitor webhook success rate di log selama 48 jam pertama. |
| User lupa password (no reset flow) | Low | Low (v1 trade-off) | Dokumentasi di landing: "Butuh bantuan login? DM @kontak". V2 priority. |
| Subdomain collision di Kamal Proxy dengan app lain di belajarcodex.com | Low | Med | VPS sudah running kamal-proxy — sebelum deploy cek `kumpulanhook.belajarcodex.com` belum ter-claim via `docker exec kamal-proxy kamal-proxy config` atau sejenisnya. |
| SQLite single-writer saat burst traffic saat launch | Low | Med | Target 300 paid user / 3 bulan tidak mendekati limit SQLite. Solid Queue async email di-skip (no email v1). Migrate Postgres kalau hit issue. |
| Mayar API key belum generated saat U7 dimulai | High | Med (blocker untuk U7/U8 implementation) | Pre-U7 user action: generate API key + webhook secret di dashboard Mayar. Simpan di `.kamal/secrets` dan `Rails.application.credentials`. Bisa paralel dengan U1-U6 supaya tidak blocking. |
| Mayar sandbox vs production webhook signature beda | Med | High (user bayar tapi tidak ter-activate) | U8 execution note: implementasi test-first dengan payload signature valid dari Mayar sandbox sebelum prod. Verify via real sandbox transaction sebelum tag production. |
| `hook_formula` tidak unique (dua hook dengan formula sama) | Med | Low | Pre-U3 verification: jalankan tally check command (lihat U3 Execution note). Kalau ada duplicate, switch seeder ke composite key `(hook_formula, category_id)`. |
| JSON `usage_examples` key berbeda per entry → rendering inconsistent | Low | Low | View helper `format_example` iterasi `each_pair`, rendering generic key-value. Ga perlu fixed schema. |
| Cloudflare ingress dengan DOCKER-USER iptables needed | Med | Med | Cek pattern app lain di VPS same — kalau mereka pakai Cloudflare-only, follow `vps-provisioning` skill untuk DOCKER-USER chain. |

---

## Documentation / Operational Notes

- **Post-launch monitoring (week 1):** watch production log untuk webhook signature failures (harus 0), checkout API errors, user stuck di paywall > 10 menit.
- **Mayar dashboard config:** register production webhook URL `https://kumpulanhook.belajarcodex.com/webhooks/mayar` setelah U9 deploy. Test via Mayar sandbox dulu.
- **Credentials management:** `MAYAR_API_KEY` dan `MAYAR_WEBHOOK_SECRET` hanya di `.kamal/secrets` (production) + `Rails.application.credentials.mayar` (encrypted). Never commit plain.
- **Support workflow (v1 manual):** user DM untuk lupa password atau webhook miss → owner query DB, set `paid_at` manual via `bin/rails console` atau `kamal app exec`.

---

## Sources & References

- **Origin document:** `docs/PRD.md`
- **Plugin skills (authoritative):** `dhh-vibecoding:*` (rails-conventions, auth-setup, schema-design-flow, tailwind-patterns, stimulus-controllers, mayar-payment-integration, solid-suite-config, kamal-deployment, vps-provisioning, rails-debug-helper)
- **External:** Mayar API docs (URL dicek via plugin skill saat U7/U8)
