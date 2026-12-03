begin;
create or replace function public.timeline_delete_empty_period(target_key text, expected_title text)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if public.timeline_has_staff_access(true) is not true then raise insufficient_privilege; end if;
  lock table public.timeline_events in share row exclusive mode;
  if exists(select 1 from public.timeline_events where period_key = target_key and is_deleted is not true) then
    raise exception 'Period is not empty';
  end if;
  update public.timeline_events set period_key = null where period_key = target_key and is_deleted;
  delete from public.timeline_periods where period_key = target_key and title = expected_title;
  if not found then raise exception 'Period changed'; end if;
end;
$$;
revoke all on function public.timeline_delete_empty_period(text,text) from public, anon;
grant execute on function public.timeline_delete_empty_period(text,text) to authenticated;
notify pgrst, 'reload schema';
commit;
