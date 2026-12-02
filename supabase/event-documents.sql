begin;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'timeline-event-documents', 'timeline-event-documents', false, 20971520,
  array['application/pdf','application/vnd.openxmlformats-officedocument.wordprocessingml.document']
)
on conflict (id) do update set
  public = false,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists timeline_document_read on storage.objects;
create policy timeline_document_read on storage.objects for select to anon, authenticated
using (
  bucket_id = 'timeline-event-documents'
  and exists (
    select 1 from public.timeline_events e
    where e.id::text = (storage.foldername(name))[1] and not e.is_deleted
  )
);

drop policy if exists timeline_document_upload on storage.objects;
create policy timeline_document_upload on storage.objects for insert to authenticated
with check (
  bucket_id = 'timeline-event-documents'
  and name ~ '^[0-9a-f-]{36}/[0-9a-f-]{36}_[A-Za-z0-9_-]+[.](docx|pdf)$'
  and public.timeline_has_staff_access(false)
  and exists (
    select 1 from public.timeline_events e
    where e.id::text = (storage.foldername(name))[1]
      and not e.is_deleted
      and (e.calendar_match_owner = auth.uid() or public.timeline_has_staff_access(true))
  )
);

drop policy if exists timeline_document_delete on storage.objects;
create policy timeline_document_delete on storage.objects for delete to authenticated
using (
  bucket_id = 'timeline-event-documents'
  and public.timeline_has_staff_access(false)
  and exists (
    select 1 from public.timeline_events e
    where e.id::text = (storage.foldername(name))[1]
      and not e.is_deleted
      and (e.calendar_match_owner = auth.uid() or public.timeline_has_staff_access(true))
  )
);

create or replace function public.timeline_document_storage_ready()
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from storage.buckets b
    where b.id = 'timeline-event-documents' and not b.public
  );
$$;

revoke all on function public.timeline_document_storage_ready() from public, anon, authenticated;
grant execute on function public.timeline_document_storage_ready() to anon, authenticated;

commit;
