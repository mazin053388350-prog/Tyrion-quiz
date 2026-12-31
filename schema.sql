-- TRION QUIZ: initial database schema for Supabase
-- Run in Supabase > SQL Editor. Review policies before using with real participants.
create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null,
  role text not null default 'moderator' check (role in ('owner','moderator')),
  created_at timestamptz not null default now()
);

create table if not exists public.teams (
  id uuid primary key default gen_random_uuid(),
  team_number integer unique not null check (team_number between 1 and 90),
  team_name text not null,
  login_code_hash text not null,
  created_at timestamptz not null default now()
);

create table if not exists public.contests (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  status text not null default 'draft' check (status in ('draft','live','finished')),
  current_question integer not null default 0,
  created_at timestamptz not null default now()
);

create table if not exists public.questions (
  id uuid primary key default gen_random_uuid(),
  contest_id uuid not null references public.contests(id) on delete cascade,
  position integer not null,
  question_text text not null,
  options jsonb not null default '[]'::jsonb,
  correct_option integer not null,
  points integer not null default 10,
  created_at timestamptz not null default now(),
  unique(contest_id, position)
);

create table if not exists public.answers (
  id uuid primary key default gen_random_uuid(),
  contest_id uuid not null references public.contests(id) on delete cascade,
  question_id uuid not null references public.questions(id) on delete cascade,
  team_id uuid not null references public.teams(id) on delete cascade,
  selected_option integer not null,
  is_correct boolean not null default false,
  submitted_at timestamptz not null default now(),
  unique(question_id, team_id)
);

create table if not exists public.scores (
  contest_id uuid not null references public.contests(id) on delete cascade,
  team_id uuid not null references public.teams(id) on delete cascade,
  points integer not null default 0,
  updated_at timestamptz not null default now(),
  primary key(contest_id, team_id)
);

alter table public.profiles enable row level security;
alter table public.teams enable row level security;
alter table public.contests enable row level security;
alter table public.questions enable row level security;
alter table public.answers enable row level security;
alter table public.scores enable row level security;

-- Authenticated moderators/owners can manage data.
create policy "profiles_read_self" on public.profiles for select to authenticated using (id = auth.uid());
create policy "profiles_update_self" on public.profiles for update to authenticated using (id = auth.uid()) with check (id = auth.uid());
create policy "moderators_manage_teams" on public.teams for all to authenticated
using (exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','moderator')))
with check (exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','moderator')));
create policy "moderators_manage_contests" on public.contests for all to authenticated
using (exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','moderator')))
with check (exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','moderator')));
create policy "moderators_manage_questions" on public.questions for all to authenticated
using (exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','moderator')))
with check (exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','moderator')));
create policy "moderators_manage_answers" on public.answers for all to authenticated
using (exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','moderator')))
with check (exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','moderator')));
create policy "moderators_manage_scores" on public.scores for all to authenticated
using (exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','moderator')))
with check (exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','moderator')));

-- Public read-only access for the display screen can be enabled later with carefully
-- scoped policies. Team authentication and answer submission must be implemented
-- through a server-side Edge Function that validates a one-time/session token.
-- Never accept a client-supplied team_id as proof of team identity.

-- Create 90 team placeholders. Replace codes with random, private codes before launch.
insert into public.teams(team_number, team_name, login_code_hash)
select n, 'فريق ' || lpad(n::text,2,'0'), crypt(encode(gen_random_bytes(18),'hex'), gen_salt('bf'))
from generate_series(1,90) as n
on conflict (team_number) do nothing;
