# PRD — KumpulanHook

**Tanggal:** 2026-04-23
**Status:** Final v1 (ready for planning)
**Stack:** Ruby on Rails 8 (DHH vibecoding style)
**Domain:** kumpulanhook.belajarcodex.com

---

## 1. Problem

Content creator di TikTok/Reels sering kehilangan viewer di 3 detik pertama karena hook pembukanya lemah. Ide kontennya bagus, tapi opening line-nya generic ("hai guys, hari ini aku mau cerita…") → retention rate rendah → video ga boost. Mereka butuh referensi hook yang terbukti menarik, tapi nyari satu-satu dari video competitor itu makan waktu, dan template-template gratisan di internet udah kepake semua orang.

## 2. Solusi singkat

**KumpulanHook** adalah web app berisi **345 hook formula + 1,000+ contoh siap pakai** dalam 7 kategori (Edukasi, Tantangan, Storytelling, Jualan, Emosi, Motivasi, Humor), bisa di-search dan di-copy sekali klik, akses selamanya dengan sekali bayar Rp 25.000.

Tiap hook berisi: **formula template** (dengan `[Variable]` placeholder), **description** (kapan dipakai), dan **3 usage example** (filled-in version sebagai inspirasi).

## 3. Target user

**Persona utama:** TikTok/Reels creator umum (niche campur — lifestyle, daily life, humor, motivasi, edukasi ringan).
- **Umur:** 18-30 tahun
- **Level:** Beginner sampai intermediate (udah posting rutin, tapi engagement stuck)
- **Pain:** Mentok ide opening, waktu ngonten terbatas (kerja/kuliah), ga mau beli course mahal
- **Willingness to pay:** Rp 20-50rb untuk sesuatu yang solve masalah langsung

**Positioning:** Bukan course, bukan coaching — ini **swipe file praktis**. Value prop: *"345 hook formula + 1,000+ contoh siap pakai, kerjaan 3 jam riset jadi 30 detik. Rp 25rb, selamanya."*

## 4. User journey

1. **Discovery** — Calon buyer lihat iklan/organic post di TikTok/IG → klik bio link → landing page
2. **Sales page** — Baca headline ("345 hook formula + 1,000+ contoh"), lihat 5 preview hook (mix quality: 3 decent + 2 killer, tiap preview tampilkan formula + 1 contoh), lihat list 7 kategori dengan count, CTA "Daftar & Unlock Rp 25rb"
3. **Register** — Isi email + password → akun dibuat dengan status `unpaid` → auto-login
4. **Paywall dashboard** — User login tapi belum bayar, landing di halaman "Unlock Access" dengan 1 tombol "Bayar Rp 25rb sekarang"
5. **Checkout** — Klik tombol → create Mayar payment dengan email user → redirect ke Mayar hosted checkout
6. **Bayar** — User bayar via QRIS / transfer / e-wallet di Mayar
7. **Webhook activation** — Mayar webhook masuk ke Rails → verify signature → set `user.paid_at = now` + `user.mayar_transaction_id = ...`
8. **Akses library** — User kembali ke site (auto-redirect dari Mayar success URL) → akses hook library full
9. **Consumption** — Browse kategori, search keyword, klik "Copy" di hook → paste ke script TikTok
10. **Return visits** — Login kapan aja di `/login` → langsung ke library (akses seumur hidup)

## 5. Must-have features (v1)

1. **Landing / sales page (public)** — headline, copy persuasif, 5 preview hook (mix quality), list kategori, CTA "Daftar & Unlock"
2. **Register page** — email + password (has_secure_password, Rails 8 auth generator), auto-login setelah submit
3. **Login + logout + session** — Standard Rails 8 session handling
4. **User model** — field: `email`, `password_digest`, `paid_at`, `mayar_transaction_id` (unique index)
5. **Paywall dashboard** — halaman default buat user `unpaid`, satu CTA besar "Bayar Rp 25rb"
6. **Mayar hosted checkout integration** — create payment dengan email user yang login, redirect, handle success/failure callback URL
7. **Mayar webhook handler** — verify signature, set `paid_at` + `mayar_transaction_id`, idempotent via unique constraint (rescue duplicate insert, return 200)
8. **Akses control** — before_action di `HooksController`: user harus login AND `paid_at.present?`, else redirect ke paywall
9. **Hook + Category models** — seed dari `db/seeds/hooks.json` (345 hook, 7 kategori). Tiap Hook punya `hook_formula`, `description`, `usage_examples` (JSON column, 3 entries), `position`, `published`, `reference_url`
10. **Hook library page (protected)** — list semua hook, filter 7 kategori via chips, search bar di `hook_formula` + `description`, mobile-first Tailwind layout. Tiap card: formula (copyable) + description (italic) + 3 examples (display only, no copy) + kategori badge
11. **Copy-to-clipboard button** — Stimulus controller HANYA di formula (examples display-only), visual feedback "Copied!" ~1.5 detik
12. **Mobile-first Tailwind CSS 4** — landing page + library page responsive

## 6. Nice-to-have (v2)

- Password reset (perlu email provider — tunda sampai v2)
- Bookmark/favorite hook
- Recently viewed section
- Share hook sebagai image/snippet
- Dark mode toggle
- Statistik hook paling banyak di-copy
- Refer-a-friend discount code

## 7. Out-of-scope (v1)

1. **Email provider / transactional email** — no welcome email, no receipt email, no set-password link
2. **Password reset / forgot password** — kalau lupa password, DM owner manual (tunda ke v2)
3. **Admin panel / CMS** — konten statis dari JSON, ga perlu interface edit
4. **Content updates after launch** — sekali seed, selesai
5. **Multi-tier pricing** — cuma satu harga
6. **Subscription / recurring billing** — strictly one-time payment
7. **Refund flow otomatis** — kalau refund, handle manual via DM
8. **Multi-user / team access** — satu akun = satu orang
9. **Login via Google/OAuth** — email + password only
10. **Mobile app native** — mobile-responsive web cukup
11. **Multi-bahasa** — Indonesia only
12. **Analytics dashboard buat buyer** — ga ada fitur "hook paling sukses di akun kamu"
13. **Affiliate program** — ga ada reseller scheme
14. **Rating/review sistem** — ga ada komentar di hook
15. **Template fill-in-the-blank** — hook plain text aja, no placeholder editing

## 8. Success criteria

**Launch (30 hari pertama):**
- 50 transaksi sukses (Rp 1.25jt revenue)
- Conversion rate visitor → register ≥ 5%
- Conversion rate register → paid ≥ 30%
- Zero payment disputes / chargeback
- Zero bug kritis (user bayar tapi ga bisa akses)

**Steady state (3 bulan):**
- 300 total paid user
- 99% uptime
- Mobile Lighthouse score ≥ 90 di landing page
- Webhook processing success rate ≥ 99.5%

**Product health:**
- Rata-rata copy action per paid user ≥ 10 (artinya produk dipakai, bukan cuma dibeli)
- NPS informal dari 10 buyer pertama ≥ 7/10

## 9. Mockup / flow sketch

```
  ┌──────────────┐
  │ Landing Page │ ── CTA "Daftar & Unlock" ──┐
  │ (5 preview)  │                            │
  └──────────────┘                            ▼
                                       ┌────────────┐
                                       │  Register  │ ── auto-login ──┐
                                       │ email+pass │                 │
                                       └────────────┘                 │
                                                                      ▼
                                                             ┌─────────────────┐
                                                             │    Paywall      │
                                                             │ "Bayar Rp 25rb" │
                                                             └────────┬────────┘
                                                                      │ klik
                                                                      ▼
                                                             ┌─────────────────┐
                                                             │ Mayar Checkout  │
                                                             │ (QRIS/Transfer) │
                                                             └────────┬────────┘
                                                                      │ bayar
                                                        ┌─────────────┴─────────────┐
                                                        ▼                           ▼
                                               [ Webhook → Rails ]         [ Redirect user ]
                                                        │                           │
                                                        │ set paid_at,              │
                                                        │ mayar_tx_id               │
                                                        └─────────────┬─────────────┘
                                                                      ▼
                                                        ┌─────────────────────────────┐
                                                        │      Hook Library (Home)    │
                                                        │  ┌───────────────────────┐  │
                                                        │  │ [Search bar]          │  │
                                                        │  │ [7 kategori chips]    │  │
                                                        │  │ ┌───────────────────┐ │  │
                                                        │  │ │ Formula + [Copy]  │ │  │
                                                        │  │ │ description...    │ │  │
                                                        │  │ │ • example 1       │ │  │
                                                        │  │ │ • example 2       │ │  │
                                                        │  │ │ • example 3       │ │  │
                                                        │  │ │ [Kategori badge]  │ │  │
                                                        │  │ └───────────────────┘ │  │
                                                        │  │ ...                   │  │
                                                        │  └───────────────────────┘  │
                                                        └─────────────────────────────┘
```

---

## Technical decisions (locked)

- **Framework:** Rails 8 vanilla + Hotwire (Turbo + Stimulus)
- **Database:** SQLite (default Rails 8 — cukup buat users + hooks + categories)
- **Deploy:** Kamal 2 ke VPS, domain `kumpulanhook.belajarcodex.com` (subdomain)
- **Auth:** `bin/rails generate authentication` (has_secure_password, Session model, Current attributes)
- **Payment:** Mayar hosted checkout + webhook (plugin dhh-vibecoding:mayar-payment-integration)
- **Webhook idempotency:** unique index di `users.mayar_transaction_id`, rescue `ActiveRecord::RecordNotUnique`, return 200
- **Email:** **NONE di v1** — no provider setup, no transactional email
- **Styling:** Tailwind CSS 4 (via plugin dhh-vibecoding:tailwind-patterns)
- **Search:** SQLite `WHERE body LIKE '%query%' COLLATE NOCASE` (case-insensitive)
- **Jobs:** Solid Queue (optional di v1, mostly sync)
- **Seed:** `db/seeds/hooks.json` → seeder load ke Hook + Category (idempotent: find_or_create_by)
- **Copy format:** plain text hooks, no templating
- **Preview strategy:** 5 hook di landing (3 decent + 2 killer), sisanya di-gate dengan register+paid

## Planning phase — next steps

PRD udah final. Lanjut ke **planning**: breakdown milestone implementasi, schema design detail, urutan build (biasanya: `rails new` → auth → hook seeding → paywall → Mayar integration → landing page → Kamal deploy).
