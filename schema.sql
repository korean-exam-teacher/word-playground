begin;
create table public.word_attempts (
  owner_id uuid not null references auth.users(id) on delete cascade,
  id uuid not null,
  created_at timestamptz not null default now(),
  student_name text not null check (length(trim(student_name)) between 1 and 40),
  class_label text not null check (length(class_label) <= 20),
  student_number text not null check (length(student_number) <= 10),
  quiz_version text not null default 'original-v1',
  picks text[] not null check (cardinality(picks) = 15 and array_ndims(picks) = 1
    and array_position(picks, null) is null
    and picks <@ array['got better','looked after','washing','stay','went shopping']),
  primary key (owner_id, id)
);
alter table public.word_attempts enable row level security;
revoke all on public.word_attempts from public, anon, authenticated;
grant select on public.word_attempts to authenticated;
create policy read_word_results on public.word_attempts for select to authenticated
using (owner_id = (select auth.uid()) or
  ((select auth.jwt()) -> 'app_metadata' -> 'word_quiz_teacher') = 'true'::jsonb);

create function public.save_word_quiz(attempt_id uuid, student_name text, class_label text, student_number text, picks text[])
returns void language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'Login required'; end if;
  insert into public.word_attempts(owner_id,id,student_name,class_label,student_number,picks)
  values (auth.uid(),attempt_id,trim(student_name),trim(class_label),trim(student_number),picks)
  on conflict (owner_id,id) do nothing;
end;
$$;
revoke all on function public.save_word_quiz(uuid,text,text,text,text[]) from public, anon, authenticated;
grant execute on function public.save_word_quiz(uuid,text,text,text,text[]) to authenticated;
commit;
