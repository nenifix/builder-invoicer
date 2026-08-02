# DEPOT — Sand-yard POS and Credit Ledger

DEPOT is a mobile-friendly point-of-sale, stock, and customer-credit application for sand yards, depots, and small building-material businesses. It uses React and Vite in the browser, Supabase for authentication and PostgreSQL, and Vercel for hosting.

Repository: <https://github.com/nenifix/builder-invoicer>

## Problems DEPOT solves

- Replaces handwritten sales books and disconnected spreadsheets.
- Records stock entering and leaving the yard through a movement ledger.
- Supports bagged products and fractional materials such as tons and cubic metres.
- Tracks customers buying on credit and their current balances.
- Prevents credit sales that exceed a customer's configured limit.
- Shows daily revenue, collections, outstanding credit, and low-stock products.
- Gives owners and cashiers one shared system on phones, tablets, and computers.
- Makes checkout atomic so a partial failure cannot create an order without its payments or stock movements.

## Current functionality

### Authentication and permissions

- Passwordless email magic-link login.
- Persistent Supabase sessions and protected routes.
- The first authenticated account becomes the `owner`; later accounts become `cashier`.
- Owner-only Settings route and product creation.
- Database-enforced owner/cashier permissions using PostgreSQL Row Level Security.
- Private authorization functions and restricted execution privileges.

### Point of sale

- Searchable product tiles with unit, price, and current stock.
- Cart quantity controls and fractional quantities for ton/m³ products.
- Walk-in or registered-customer sales.
- Cash, Mobile Money, bank-transfer, and customer-account choices.
- Automatic totals and customer credit-limit enforcement.
- Unique client transaction IDs for idempotent checkout.
- Atomic `create_sale` database function creates the order, items, payments, receipt numbers, stock movements, and updated stock balance in one transaction.
- Checkout is disabled while offline to prevent unrecorded sales.

### Products and stock

- Searchable product catalogue.
- Product name, unit, sale price, purchase price, low-stock threshold, and active state.
- Stock receiving and append-only movement records.
- Automatic stock deduction when a sale completes.
- Green, amber, and red stock indicators.
- Negative stock remains visible and does not block urgent yard sales.
- Seeded units: 25 kg bag, 50 kg bag, ton, cubic metre, truckload, and piece.

### Customers and credit

- Customer records with name, phone, notes, credit limit, and calculated balance.
- Credit sale requires a registered customer.
- Existing debt is included when validating a new credit sale.
- Database-level hard block when a sale would exceed the credit limit.

### Orders, payments, reports, and settings

- Order list with number, customer, time, total, balance, and status.
- Sequential order and payment numbers such as `SO-2026-00001`.
- Payment records linked to the order, customer, method, and receiving employee.
- Daily orders, revenue, collections, and credit issued.
- Receivables and low-stock reports.
- Owner settings for brand name, currency, and receipt footer.

### PWA and hosting

- Responsive desktop sidebar and mobile bottom navigation.
- Installable PWA manifest and automatically updating service worker.
- Cached application shell with an offline warning.
- Vercel SPA rewrite configuration for deep links such as `/orders` and `/customers`.
- Browser code uses only the Supabase publishable key—never a secret or service-role key.

## Known gaps before full production use

The current repository is a functional MVP foundation, not the completed final release. These items remain:

- Printable 80 mm receipt and WhatsApp receipt sharing.
- Split-tender interface, cash-change calculation, and Mobile Money reference input.
- Customer detail page, full ledger, debt-payment form, and payment allocation.
- Individual order detail, cancellation, and stock reversal.
- Product editing, manual stock adjustment reasons, and visible movement history.
- Settings-driven currency across every screen.
- Discount and owner price-override interfaces.
- Keyboard shortcuts and an explicit PWA install button.
- Complete mutation error feedback and automated tests.
- A verified production build and migration against the intended Supabase project.

Do not treat the application as production-ready until the deployment checklist and business acceptance tests below pass.

## Technology

- React 18 + TypeScript + Vite
- Tailwind CSS
- TanStack Query
- Supabase Auth, PostgreSQL, Data API, and RLS
- `vite-plugin-pwa`
- Vercel

## Local development

### Requirements

- Node.js 22 or newer recommended
- npm
- A Supabase project

### Configure the application

```bash
git clone https://github.com/nenifix/builder-invoicer.git
cd builder-invoicer
npm install
```

Copy `.env.example` to `.env.local`:

```env
VITE_SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co
VITE_SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
```

Use the project's publishable key. A legacy `anon` key can work for compatibility, but never put a Supabase secret or `service_role` key in any `VITE_` variable because Vite exposes these values to the browser.

Start the application:

```bash
npm run dev
```

The local URL is normally `http://localhost:5173`.

## Configure Supabase

### 1. Create the project

Create a Supabase project and keep its database password in a secure password manager. The frontend does not need that password.

### 2. Apply the database migration

Open Supabase Dashboard → SQL Editor, copy the complete contents of:

```text
supabase/migrations/20260802000100_depot_mvp.sql
```

Run it once. The migration creates the tables, constraints, views, triggers, seed data, RLS policies, explicit Data API grants, and atomic checkout function.

New Supabase projects no longer expose new public tables to the Data API automatically. This repository deliberately grants only the authenticated permissions used by the app; do not replace them with blanket anonymous grants.

### 3. Verify database security

In Supabase Dashboard:

1. Open Database → Tables and confirm RLS is enabled on every public table.
2. Open Database → Advisors and resolve any security errors before launch.
3. Confirm the browser is configured with the publishable key only.
4. Confirm unauthenticated visitors cannot read business tables.
5. Confirm a cashier cannot change Settings or override a product price.

### 4. Configure magic-link redirects

Open Authentication → URL Configuration.

- During local development, add `http://localhost:5173/**` to Redirect URLs.
- After the first Vercel deployment, set Site URL to the exact production URL, for example `https://builder-invoicer.vercel.app`.
- Add the exact production callback pattern, for example `https://builder-invoicer.vercel.app/**`.
- If preview authentication is required, add a restricted Vercel preview pattern matching your team/account slug. Avoid a broad wildcard for production.

### 5. Onboard accounts safely

The first user who authenticates becomes the owner. Perform the first login yourself immediately after deploying. Confirm the profile role is `owner`, then create or invite the intended staff accounts. Disable open signup after onboarding if public self-registration is not required.

## Deploy to Vercel

### 1. Import the repository

In Vercel, choose Add New → Project and import:

```text
nenifix/builder-invoicer
```

Use these project settings:

| Setting | Value |
|---|---|
| Root Directory | `./` |
| Framework Preset | Vite |
| Install Command | `npm install` |
| Build Command | `npm run build` |
| Output Directory | `dist` |

The whole repository is deployed. Do not select `src`, `public`, or `dist` as the Vercel root directory.

### 2. Add environment variables

Add these in Vercel → Project Settings → Environment Variables:

```text
VITE_SUPABASE_URL
VITE_SUPABASE_PUBLISHABLE_KEY
```

Apply them to Production and Preview if both environments should connect to the same Supabase project. For stronger isolation, use a separate Supabase project for preview deployments.

### 3. Deploy and configure Auth

Deploy once to obtain the production Vercel URL. Return to Supabase Authentication → URL Configuration and set the Site URL and allowed redirect URLs as described above. Redeploy only if environment variables changed after the first build.

The included `vercel.json` rewrites application routes to `index.html`, so opening a deep link or refreshing `/pos`, `/orders`, or `/reports` works correctly.

## Post-deployment acceptance checks

Run these checks from the production Vercel URL:

- [ ] Login email returns to the correct production domain.
- [ ] First account is an owner and a later account is a cashier.
- [ ] Owner can open Settings; cashier is redirected away.
- [ ] Create a customer and product, then receive opening stock.
- [ ] Complete a cash sale and verify the order, payment, and negative stock movement.
- [ ] Repeat the transaction request with the same client UUID and confirm it is not duplicated.
- [ ] Complete a credit sale within the customer's limit.
- [ ] Confirm a cashier is blocked beyond the credit limit.
- [ ] Verify daily sales, receivables, and low-stock reports.
- [ ] Confirm an unauthenticated browser cannot read database tables.
- [ ] Refresh each application route directly and confirm Vercel does not return 404.
- [ ] Install the PWA on Android Chrome and confirm it opens in standalone mode.
- [ ] Run `npm run build` with zero TypeScript errors before declaring the release ready.

## Updating the deployment

Vercel automatically creates a new deployment whenever changes are pushed to `main`. Database changes must be added as new migration files under `supabase/migrations`; never edit an already-applied production migration to represent a new schema change.

Before each release:

```bash
npm install
npm run build
```

Then review Supabase Database Advisors, push the code, test the Vercel preview, and promote the deployment only after the acceptance checks pass.

## Repository structure

```text
src/                 React application
src/pages/           POS, products, customers, orders, reports, settings
src/lib/supabase.ts  Browser Supabase client
public/              PWA and brand assets
supabase/migrations/ Database schema, RLS, functions, and seed data
vercel.json           SPA deep-link routing
.env.example          Required public environment variables
```

## Security reminders

- Never commit `.env.local`.
- Never expose the database password, secret key, or service-role key.
- Never disable RLS to fix an application error.
- Treat authorization checks in the UI as convenience only; enforce permissions in PostgreSQL.
- Review every `SECURITY DEFINER` function and revoke public execution by default.
- Back up important business data and test restoration before relying on the app operationally.

## Developed by Nenifix

DEPOT is designed and developed by [Nenifix](https://nenifix.com), a Ghana-based brand-engineering, digital-solutions, fabrication, and STEM-education company founded by Godwin Appiah.

Nenifix works where business operations, design, engineering, and technology meet. Its work spans brand strategy and identity, software and digital platforms, print and packaging, signage and fabrication, as well as practical robotics, AI, and STEM-learning programmes. This combination gives the company a grounded understanding of both the physical workplace and the digital systems needed to run it.

DEPOT reflects that approach. It is not conceived as generic invoicing software: it is a practical operating tool for African sand yards, depots, and building-material businesses that need clearer sales records, honest stock movement, controlled customer credit, and mobile access without maintaining expensive server infrastructure.

Nenifix builds systems that are:

- **Practical:** designed around the way people actually work.
- **Accessible:** straightforward for owners, cashiers, and operational teams.
- **Locally grounded:** informed by Ghanaian and wider African business conditions.
- **Secure and scalable:** built on modern platforms with room for responsible growth.
- **Connected:** bringing brand, physical operations, and digital tools into one coherent experience.

Learn more at [nenifix.com](https://nenifix.com).

## License

No license has been granted yet. Add an explicit license before inviting outside contributions or reuse.
