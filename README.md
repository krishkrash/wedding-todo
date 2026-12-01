# Wedding To-Do List

A shared family checklist for General, Mehndi, Engagement, Haldi and Marriage tasks.

- `index.html` is the whole website. It has no build step.
- `supabase/schema.sql` creates the database tables and functions.
- Tasks are stored in Supabase. The database checks a family passcode on every call and stores only its hash.
- The Supabase publishable key in `index.html` is meant to be public. Never add the passcode or a secret key to this repository.
