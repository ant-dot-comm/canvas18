-- Attack tests for the data guardrails. Run against a fresh local database with the seed loaded:
--   psql -d <db> -f supabase/tests/guardrails.sql
-- Each line prints what it expects; every result should match. Never run against production.
\set ON_ERROR_STOP 0
select (select id from players where user_id='11111111-0000-0000-0000-000000000002') as bea,
       (select id from players where user_id='11111111-0000-0000-0000-000000000004') as lou,
       (select id from players where user_id='11111111-0000-0000-0000-000000000005') as tia,
       (select id from players where user_id='11111111-0000-0000-0000-000000000001') as sam,
       (select id from duels limit 1) as duel,
       (select id from rounds where holes='back9' and group_id is not null limit 1) as b9 \gset

begin;
set local role authenticated;
-- LOU (not in Saturday Crew)
select set_config('request.jwt.claim.sub','11111111-0000-0000-0000-000000000004',true); savepoint a;
savepoint a; \echo 1 lou mints invite to crew (expect RLS error)
insert into invites(kind,target_id,created_by) values('group','33333333-0000-0000-0000-000000000001',auth.uid()); rollback to a;
\echo 2 blank nickname (expect check error)
update profiles set nickname='   ' where id=auth.uid(); rollback to a;
\echo 3 31-char nickname (expect check error)
update profiles set nickname=repeat('x',31) where id=auth.uid(); rollback to a;
\echo 4 good nickname (expect UPDATE 1)
update profiles set nickname='Lou Brush' where id=auth.uid(); rollback to a;
-- GUS (owner of crew)
select set_config('request.jwt.claim.sub','11111111-0000-0000-0000-000000000003',true); savepoint a;
\echo 5 gus takes over guest account link (expect permission denied)
update players set user_id=auth.uid() where id='44444444-0000-0000-0000-000000000001'; rollback to a;
\echo 6 gus renames guest (expect UPDATE 1)
update players set name='Ricky' where id='44444444-0000-0000-0000-000000000001'; rollback to a;
\echo 7 gus tags round into Myrtle Beach, not a member (expect RLS error)
update rounds set group_id='33333333-0000-0000-0000-000000000003' where id=:'b9'; rollback to a;
\echo 8 gus sets share slug (expect permission denied)
update rounds set share_slug='aaaa' where id=:'b9'; rollback to a;
\echo 9 gus scores lou, not in round (expect RLS error)
insert into hole_scores(round_id,player_id,hole,strokes) values(:'b9',:'lou',12,4); rollback to a;
\echo 10 gus moves a score to another hole (expect permission denied)
update hole_scores set hole=1 where round_id=:'b9'; rollback to a;
\echo 11 gus enters hole 3 in a back-nine round (expect hole error)
insert into hole_scores(round_id,player_id,hole,strokes) select round_id, player_id, 3, 4 from round_players where round_id=:'b9' limit 1; rollback to a;
\echo 12 gus edits strokes on back nine (expect UPDATE >0)
update hole_scores set strokes=5 where round_id=:'b9' and hole=12; rollback to a;
\echo 13 gus makes crew invite (expect INSERT 0 1)
insert into invites(kind,target_id,created_by) values('group','33333333-0000-0000-0000-000000000001',auth.uid()); rollback to a;
-- TIA (admin of Myrtle, owner is Bea)
select set_config('request.jwt.claim.sub','11111111-0000-0000-0000-000000000005',true); savepoint a;
\echo 14 tia promotes self to owner (expect RLS error)
update group_members set role='owner' where player_id=:'tia' and group_id=(select id from groups where name='Myrtle Beach 2027'); rollback to a;
\echo 15 tia removes owner bea (expect DELETE 0)
delete from group_members where player_id=:'bea' and group_id=(select id from groups where name='Myrtle Beach 2027'); rollback to a;
\echo 16 tia adds lou account directly (expect RLS error)
insert into group_members(group_id,player_id) values((select id from groups where name='Myrtle Beach 2027'),:'lou'); rollback to a;
-- BEA (duel challenger)
select set_config('request.jwt.claim.sub','11111111-0000-0000-0000-000000000002',true); savepoint a;
\echo 17 bea declares herself duel winner (expect permission denied)
update duels set winner_id=:'bea'; rollback to a;
\echo 18 bea challenges herself (expect check error)
insert into duels(challenger_id,opponent_id) values(:'bea',:'bea'); rollback to a;
rollback;
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-0000-0000-0000-000000000004',true); savepoint a;
\echo 20 lou nickname of two tabs (expect check error)
update profiles set nickname=E'\t\t' where id=auth.uid(); rollback to a;
\echo 21 lou nickname with nbsp padding (expect check error)
update profiles set nickname=E'\u00a0Lou\u00a0' where id=auth.uid(); rollback to a;
\echo 22 lou challenges stranger sam found via search (expect INSERT 0 1)
insert into duels(challenger_id,opponent_id) values(my_player_id(), :'sam'); rollback to a;
\echo 23 lou challenges a guest (expect RLS error)
insert into duels(challenger_id,opponent_id) values(my_player_id(), '44444444-0000-0000-0000-000000000001'); rollback to a;
select set_config('request.jwt.claim.sub','11111111-0000-0000-0000-000000000002',true); savepoint a;
\echo 24 bea challenger marks duel settled (expect duel error)
update duels set status='settled' where id=:'duel'; rollback to a;
\echo 25 bea challenger cancels duel (expect UPDATE 1)
update duels set status='canceled' where id=:'duel'; rollback to a;
\echo 26 bea admin settles active event by hand (expect events error)
update events set status='settled' where id='55555555-0000-0000-0000-000000000003'; rollback to a;
\echo 27 bea renames event (expect UPDATE 0 or 1, no error)
update events set name='Winter Classic II' where id='55555555-0000-0000-0000-000000000003'; rollback to a;
select set_config('request.jwt.claim.sub','11111111-0000-0000-0000-000000000003',true); savepoint a;
\echo 28 gus reopens final round (expect reopen error)
update rounds set status='live' where id=(select id from rounds where scorer_id=auth.uid() and status='final' limit 1); rollback to a;
\echo 29 gus switches back-nine round with scores to front9 (expect layout error)
update rounds set holes='front9' where id=(select id from rounds where scorer_id=auth.uid() and holes='back9' limit 1); rollback to a;
rollback;
begin;
\echo 19 signup with 200-char name and blank name (expect two rows, 80 chars and New player)
insert into auth.users(id,email,raw_user_meta_data) values (gen_random_uuid(),'a@x',jsonb_build_object('full_name',repeat('y',200))), (gen_random_uuid(),'b@x',jsonb_build_object('full_name','   '));
select char_length(p.real_name), pl.name from profiles p join players pl on pl.user_id=p.id where p.id in (select id from auth.users where email in ('a@x','b@x')) order by 1 desc;
rollback;
