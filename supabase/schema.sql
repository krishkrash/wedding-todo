-- Shared wedding to-do list. Browsers can't reach these tables directly.
-- Every public function checks the family passcode first.
-- Before first use, store the SHA-256 hash of a long random passcode
-- (lowercase letters and digits, no dashes) in wedding_todo.access.
create schema wedding_todo;
revoke all on schema wedding_todo from public, anon, authenticated;

create table wedding_todo.access (
  only_row boolean primary key default true check (only_row),
  code_hash text not null check (code_hash ~ '^[0-9a-f]{64}$')
);
create table wedding_todo.task (
  id text primary key check (id ~ '^[A-Za-z0-9-]{1,64}$'),
  event text not null check (event in ('general', 'mehndi', 'engagement', 'haldi', 'marriage')),
  text text not null check (char_length(btrim(text)) between 1 and 200),
  done boolean not null default false,
  sort_order bigint not null
);
alter table wedding_todo.access enable row level security;
alter table wedding_todo.task enable row level security;
revoke all on all tables in schema wedding_todo from public, anon, authenticated;

create function wedding_todo.check_code(p_code text) returns void
language plpgsql stable security definer set search_path = '' as $$
begin
  if p_code is null or length(p_code) > 100 or not exists (
    select 1 from wedding_todo.access
    where code_hash = encode(sha256(convert_to(p_code, 'UTF8')), 'hex')
  ) then
    raise exception 'Wrong passcode' using errcode = '28000';
  end if;
end $$;

create function public.wedding_todo_list(p_code text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  perform wedding_todo.check_code(p_code);
  return (
    select coalesce(jsonb_agg(jsonb_build_object(
      'id', t.id, 'event', t.event, 'text', t.text, 'done', t.done, 'order', t.sort_order
    ) order by t.sort_order, t.id), '[]'::jsonb)
    from wedding_todo.task t
  );
end $$;

create function public.wedding_todo_save(
  p_code text, p_id text, p_event text, p_text text, p_done boolean, p_order bigint
) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform wedding_todo.check_code(p_code);
  if (select count(*) from wedding_todo.task) >= 1000
     and not exists (select 1 from wedding_todo.task where id = p_id) then
    raise exception 'List is full' using errcode = '54000';
  end if;
  insert into wedding_todo.task (id, event, text, done, sort_order)
  values (p_id, p_event, btrim(p_text), p_done, p_order)
  on conflict (id) do update set event = excluded.event, text = excluded.text,
    done = excluded.done, sort_order = excluded.sort_order;
end $$;

create function public.wedding_todo_set_done(p_code text, p_id text, p_done boolean) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform wedding_todo.check_code(p_code);
  update wedding_todo.task set done = p_done where id = p_id;
end $$;

create function public.wedding_todo_delete(p_code text, p_id text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform wedding_todo.check_code(p_code);
  delete from wedding_todo.task where id = p_id;
end $$;

revoke all on function wedding_todo.check_code(text) from public, anon, authenticated;
revoke all on function public.wedding_todo_list(text) from public, anon, authenticated;
revoke all on function public.wedding_todo_save(text, text, text, text, boolean, bigint) from public, anon, authenticated;
revoke all on function public.wedding_todo_set_done(text, text, boolean) from public, anon, authenticated;
revoke all on function public.wedding_todo_delete(text, text) from public, anon, authenticated;
grant execute on function public.wedding_todo_list(text) to anon;
grant execute on function public.wedding_todo_save(text, text, text, text, boolean, bigint) to anon;
grant execute on function public.wedding_todo_set_done(text, text, boolean) to anon;
grant execute on function public.wedding_todo_delete(text, text) to anon;
