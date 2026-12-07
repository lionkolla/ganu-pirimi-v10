# Ganu Pirimi V10 deployment

## Supabase

1. Create a Supabase project.
2. In **Authentication → Providers**, enable **Anonymous Sign-Ins**.
3. In **SQL Editor**, paste and run the complete `setup.sql` file once.
4. In **Project Settings → API**, copy the Project URL and the publishable key
   (or legacy public `anon` key).
5. Paste those two public values into `config.js`.

After deployment, players open your project-specific URL, for example
`https://ganu-pirimi-v10.vercel.app`. The game loads `config.js` automatically
and connects directly to your Supabase project.

Never use the `service_role` secret in this browser game or in a public repository.

If an older `setup.sql` was already installed, run this updated file again. It
safely replaces the room function and adds online AI without deleting the table.

## Test multiplayer

Serve this directory over HTTP and open it in two different browser profiles or
devices. Choose **Online Duel** on both. Create a room on one device, join using
the six-character code on the other, add or remove AI classmates if desired, and
start from the host device.

## Vercel

Import this directory into Vercel. Choose **Other** for Framework Preset, leave
Build Command empty, and use `.` for Output Directory. Deploy. The production
entry page is `index.html`; multiplayer traffic goes directly to Supabase.

## Before public matchmaking

The current implementation is designed for private rooms. Add rate limiting,
room expiry, reconnect/host migration, abuse controls, CAPTCHA and server-side
score validation before promoting it as a public competitive service.
