-- Enable anonymous sign-ins in Authentication > Providers before playing.
create table if not exists public.ganu_rooms(code text primary key, state jsonb not null);
alter table public.ganu_rooms enable row level security;
revoke all on public.ganu_rooms from anon, authenticated;
create or replace function public.ganu_action(p_code text,p_action text,p_payload jsonb default '{}') returns jsonb language plpgsql security definer set search_path=public as $$
declare s jsonb; u text:=auth.uid()::text; r int; k text; nowms bigint:=floor(extract(epoch from clock_timestamp())*1000); n int; unready int;
begin
if u is null then raise exception 'Sign in required'; end if;
if p_code !~ '^[A-Z0-9]{6}$' then raise exception 'Invalid code'; end if;
if p_action='create' then
 if jsonb_typeof(p_payload->'letters') <> 'array' or jsonb_array_length(p_payload->'letters')<>5 or p_payload->>'lang' not in ('si','en') then raise exception 'Invalid settings'; end if;
 s:=jsonb_build_object('host',u,'players',jsonb_build_object(u,left(coalesce(p_payload->>'name','Player'),24)),'avatars',jsonb_build_object(u,least(5,greatest(0,coalesce((p_payload->>'avatar')::int,0)))),'ready',jsonb_build_object(u,true),'lang',p_payload->>'lang','letters',p_payload->'letters','duration',60,'round',0,'phase','lobby','deadline',0,'answers','{}'::jsonb,'votes','{}'::jsonb);
 insert into ganu_rooms values(p_code,s); return s;
end if;
select state into s from ganu_rooms where code=p_code for update;
if s is null then raise exception 'Room not found'; end if;
if p_action='join' and not (s->'players' ? u) then
 select count(*) into n from jsonb_object_keys(s->'players');
 if s->>'phase'<>'lobby' or n>=8 then raise exception 'Room unavailable'; end if;
 s:=jsonb_set(s,array['players',u],to_jsonb(left(coalesce(p_payload->>'name','Player'),24)));
 s:=jsonb_set(s,array['avatars',u],to_jsonb(least(5,greatest(0,coalesce((p_payload->>'avatar')::int,0)))));
 s:=jsonb_set(s,array['ready',u],'false'::jsonb);
end if;
if p_action='add_bot' then
 if s->>'host'<>u or s->>'phase'<>'lobby' then raise exception 'Host can add AI only in lobby'; end if;
 select count(*) into n from jsonb_object_keys(s->'players');
 if n>=8 then raise exception 'Room is full'; end if;
 if p_payload->>'bot_id' !~ '^bot_[1-7]$' then raise exception 'Invalid AI id'; end if;
 s:=jsonb_set(s,array['players',p_payload->>'bot_id'],to_jsonb(left(coalesce(p_payload->>'name','AI Classmate'),24)));
 s:=jsonb_set(s,array['avatars',p_payload->>'bot_id'],to_jsonb(least(5,greatest(0,coalesce((p_payload->>'avatar')::int,0)))));
 s:=jsonb_set(s,array['ready',p_payload->>'bot_id'],'true'::jsonb);
elsif p_action='remove_bot' then
 if s->>'host'<>u or s->>'phase'<>'lobby' or p_payload->>'bot_id' !~ '^bot_[1-7]$' then raise exception 'Cannot remove AI'; end if;
 s:=jsonb_set(s,'{players}',(s->'players')-(p_payload->>'bot_id'));
 s:=jsonb_set(s,'{avatars}',(s->'avatars')-(p_payload->>'bot_id'));
 s:=jsonb_set(s,'{ready}',(s->'ready')-(p_payload->>'bot_id'));
end if;
if not (s->'players' ? u) then raise exception 'Join first'; end if;
r:=(s->>'round')::int; k:=r::text;
if s->>'phase'='play' and nowms >= (s->>'deadline')::bigint then s:=jsonb_set(s,'{phase}','"review"'); end if;
if p_action='toggle_ready' and s->>'phase'='lobby' then
 s:=jsonb_set(s,array['ready',u],to_jsonb(coalesce((p_payload->>'ready')::boolean,false)));
end if;
if p_action='start' then
 if s->>'host'<>u or s->>'phase' not in ('lobby','review') then raise exception 'Cannot advance'; end if;
 select count(*) into n from jsonb_object_keys(s->'players'); if n<2 then raise exception 'Need two players'; end if;
 select count(*) into unready from jsonb_object_keys(s->'players') p(id) where id<>u and id !~ '^bot_' and not coalesce((s->'ready'->>id)::boolean,false);
 if unready>0 then raise exception 'Waiting for players to be ready'; end if;
 if r>=5 then s:=jsonb_set(s,'{phase}','"done"'); else r:=r+1; s:=s||jsonb_build_object('round',r,'phase','play','deadline',nowms+60000); s:=jsonb_set(s,array['answers',r::text],'{}'); s:=jsonb_set(s,array['votes',r::text],'{}'); end if;
elsif p_action in ('save','stop') and s->>'phase'='play' and (p_payload->>'round')::int=r then
 if jsonb_typeof(p_payload->'answers')<>'array' or jsonb_array_length(p_payload->'answers')<>6 or length((p_payload->'answers')::text)>1800 then raise exception 'Invalid answers'; end if;
 s:=jsonb_set(s,array['answers',k,u],p_payload->'answers');
 if p_action='stop' then s:=jsonb_set(s,'{deadline}',to_jsonb(least((s->>'deadline')::bigint,nowms+1500))); end if;
elsif p_action='save_bot' and s->>'host'=u and s->>'phase'='play' and (p_payload->>'round')::int=r then
 if p_payload->>'bot_id' !~ '^bot_[1-7]$' or not (s->'players' ? (p_payload->>'bot_id')) then raise exception 'Invalid AI player'; end if;
 if jsonb_typeof(p_payload->'answers')<>'array' or jsonb_array_length(p_payload->'answers')<>6 or length((p_payload->'answers')::text)>1800 then raise exception 'Invalid AI answers'; end if;
 s:=jsonb_set(s,array['answers',k,p_payload->>'bot_id'],p_payload->'answers');
elsif p_action='vote' and s->>'phase'='review' and (p_payload->>'round')::int=r then
 if not (s->'players' ? (p_payload->>'target')) or (p_payload->>'target')=u or (p_payload->>'category')::int not between 0 and 5 then raise exception 'Invalid vote'; end if;
 s:=jsonb_set(s,array['votes',k,(p_payload->>'target')||':'||(p_payload->>'category')],coalesce(s->'votes'->k->((p_payload->>'target')||':'||(p_payload->>'category')),'{}')||jsonb_build_object(u,(p_payload->>'yes')::boolean));
end if;
update ganu_rooms set state=s where code=p_code;
-- Hide current opponents' answers while the round is open.
if s->>'phase'='play' then s:=jsonb_set(s,array['answers',r::text],jsonb_build_object(u,coalesce(s->'answers'->r::text->u,'[]'))); end if;
return s;
end $$;
revoke all on function public.ganu_action(text,text,jsonb) from public;
grant execute on function public.ganu_action(text,text,jsonb) to authenticated;
