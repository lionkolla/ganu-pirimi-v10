GANU PIRIMI V10 — PREMIUM CINEMATIC MAIN MENU

Open Ganu_Pirimi_V10.html in a modern browser.

For the complete V10 experience, open index.html. It adds the redesigned gameplay
interface: simple setup, prominent letter and timer, responsive answer grids,
sticky STOP control, cleaner scoring tables and mobile-friendly touch targets.

V10 adds a responsive cinematic menu based on the supplied mockup while loading the
complete V9 game in V9_core.html. Both pages share the same origin and localStorage,
so V9 best scores, XP, profile, audio, graphics and environment preferences remain
compatible. Online Duel still requires the Supabase configuration described by V9.

Files:
- Ganu_Pirimi_V10.html — V10 launcher and premium menu
- V10_core.html — V9 gameplay with matching avatars and online AI players
- art/ — supplied mockup and original V9 art
- setup.sql — optional Supabase multiplayer database setup

Online hosts can add or remove AI classmates in the lobby. Run the latest
setup.sql in Supabase before using this feature.
