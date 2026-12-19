-- =====================================================================
-- User settings: notification choices and the weight unit.
--   * notifications_on = false silences every push (and the app cancels
--     its phone reminders). The inbox still keeps the notifications.
--   * muted_types lists the notification types the user doesn't want
--     pushed (e.g. 'chat_message').
--   * Weights are always stored in kg; weight_unit only changes how they
--     are shown and typed, and weight_step is the +/- step in that unit.
-- No row = the defaults (everything on, kg, 2.5).
-- =====================================================================

create table user_settings (
  user_id           uuid primary key references profiles(id) on delete cascade,
  notifications_on  boolean not null default true,
  muted_types       text[] not null default '{}',
  weight_unit       text not null default 'kg' check (weight_unit in ('kg', 'lb')),
  weight_step       numeric(3,1) not null default 2.5 check (weight_step in (1, 2.5)),
  updated_at        timestamptz not null default now()
);

create trigger touch_updated_at before update on user_settings
  for each row execute function private.touch_updated_at();

alter table user_settings enable row level security;
create policy user_settings_own on user_settings for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

grant select, insert, update, delete on user_settings to authenticated;

-- True when the user wants this notification type pushed to their phone.
create or replace function private.wants_push(p_user uuid, p_type text)
returns boolean language sql stable security definer set search_path = public as $$
  select (select default_push from notification_types where key = p_type)
         and not exists (select 1 from user_settings s
                         where s.user_id = p_user
                           and (not s.notifications_on or p_type = any (s.muted_types)));
$$;

create or replace function private.push_notification()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_url text;
begin
  if not private.wants_push(new.recipient_id, new.type_key) then
    return new;
  end if;
  if to_regclass('vault.decrypted_secrets') is null
     or not exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                    where n.nspname = 'net' and p.proname = 'http_post') then
    return new;
  end if;
  execute $q$select decrypted_secret from vault.decrypted_secrets where name = 'project_url'$q$ into v_url;
  if v_url is null then
    return new;
  end if;
  execute $q$select net.http_post(url := $1, body := $2)$q$
    using v_url || '/functions/v1/send-push', jsonb_build_object('notification_id', new.id);
  return new;
end $$;
