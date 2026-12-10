-- Batch 3: support messages to the owner, and weekly prizes for the top 3
-- of the leaderboard (paid every Monday by pg_cron).

-- ---------------------------------------------------------------- support
create table public.support_tickets (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles (id) on delete cascade,
  topic text not null check (topic in ('cashout', 'coins', 'bug', 'idea', 'other')),
  message text not null check (length(message) between 5 and 2000),
  status text not null default 'open' check (status in ('open', 'closed')),
  reply text,
  created_at timestamptz not null default now()
);
create index support_tickets_status_idx on public.support_tickets (status, created_at);
alter table public.support_tickets enable row level security;
revoke all on public.support_tickets from anon, authenticated;

-- At most 5 messages a day per player (spam guard).
create function public.submit_ticket(p_topic text, p_message text) returns void
language plpgsql security definer set search_path = public as $$
declare uid uuid := _require_user();
begin
  if (select count(*) from support_tickets
      where user_id = uid and created_at >= now() - interval '1 day') >= 5 then
    raise exception 'too_many_tickets';
  end if;
  insert into support_tickets (user_id, topic, message) values (uid, p_topic, trim(p_message));
exception when check_violation then raise exception 'bad_ticket';
end $$;

create function public.admin_tickets(p_status text default 'open') returns json
language plpgsql stable security definer set search_path = public as $$
begin
  perform _require_admin();
  return (select coalesce(json_agg(row_to_json(t) order by t.created_at), '[]'::json) from (
    select s.id, s.user_id, s.topic, s.message, s.status, s.reply, s.created_at,
           coalesce(p.display_name, 'player_' || substr(md5(p.id::text), 1, 5)) as handle,
           u.email
    from support_tickets s join profiles p on p.id = s.user_id
    join auth.users u on u.id = s.user_id
    where s.status = p_status order by s.created_at limit 100) t);
end $$;

-- Close a ticket, optionally with a reply the player gets as a message.
create function public.admin_close_ticket(p_id bigint, p_reply text default null) returns void
language plpgsql security definer set search_path = public as $$
declare aid uuid := _require_admin(); t support_tickets;
begin
  update support_tickets set status = 'closed', reply = nullif(trim(p_reply), '')
    where id = p_id and status = 'open' returning * into t;
  if not found then raise exception 'not_found'; end if;
  if t.reply is not null then
    insert into notifications (user_id, kind, title, body)
      values (t.user_id, 'support_reply', null, t.reply);
  end if;
  insert into admin_log (admin_id, action, target, detail)
    values (aid, 'ticket_close', p_id::text, jsonb_build_object('replied', t.reply is not null));
end $$;

-- ---------------------------------------------------------------- weekly prizes
-- Top 3 by coins earned last week (Monday to Monday, UTC) get 1,000 / 500 /
-- 250 coins. Safe to run twice: a prize is paid once per week and rank.
create function public.pay_weekly_prizes() returns integer
language plpgsql security definer set search_path = public as $$
declare
  wk_end timestamptz := date_trunc('week', now());
  wk_start timestamptz := wk_end - interval '7 days';
  wk text := to_char(wk_start, 'IYYY-IW');
  r record;
  paid integer := 0;
begin
  for r in
    select l.user_id, sum(l.amount) as coins,
           row_number() over (order by sum(l.amount) desc, min(l.created_at)) as rank
    from coin_ledger l join profiles p on p.id = l.user_id and not p.is_banned
    where l.amount > 0 and l.source not in ('adjustment', 'withdrawal')
      and l.created_at >= wk_start and l.created_at < wk_end
    group by l.user_id
    order by coins desc limit 3
  loop
    if not exists (select 1 from coin_ledger where source = 'adjustment'
                   and ref = 'weekprize:' || wk || ':' || r.rank) then
      insert into coin_ledger (user_id, amount, source, ref)
        values (r.user_id, (array[1000, 500, 250])[r.rank], 'adjustment',
                'weekprize:' || wk || ':' || r.rank);
      insert into notifications (user_id, kind, data)
        values (r.user_id, 'week_prize',
                jsonb_build_object('rank', r.rank, 'coins', (array[1000, 500, 250])[r.rank]));
      paid := paid + 1;
    end if;
  end loop;
  return paid;
end $$;

revoke all on function public.pay_weekly_prizes() from public, anon, authenticated;
revoke execute on function public.submit_ticket(text, text), public.admin_tickets(text),
  public.admin_close_ticket(bigint, text) from public, anon;
grant execute on function public.submit_ticket(text, text), public.admin_tickets(text),
  public.admin_close_ticket(bigint, text) to authenticated;

create extension if not exists pg_cron;
select cron.schedule('vello-weekly-prizes', '5 0 * * 1', 'select public.pay_weekly_prizes()');
