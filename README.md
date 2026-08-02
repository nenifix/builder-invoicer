# DEPOT MVP

Sand-yard POS, stock movement ledger, and customer credit tracking. Built with React, Vite, Supabase, and an installable PWA shell for Vercel.

## Local setup

1. Create a Supabase project.
2. Run `supabase/migrations/20260802000100_depot_mvp.sql` in the Supabase SQL editor.
3. Copy `.env.example` to `.env.local` and add the project URL and publishable key.
4. In Supabase Auth → URL Configuration, set the Site URL to the production Vercel URL and add `http://localhost:5173/**` as a development redirect URL.
5. Run `npm install`, then `npm run dev`.

The first user to authenticate becomes the owner. Later users become cashiers. For a real deployment, create staff accounts deliberately and disable open signup after onboarding.

## Vercel

Import the repository, select the Vite preset, and add `VITE_SUPABASE_URL` and `VITE_SUPABASE_PUBLISHABLE_KEY`. The included `vercel.json` provides SPA deep-link routing.

Run `npm run build` before deploying. Never put a Supabase secret or service-role key in a `VITE_` variable.
