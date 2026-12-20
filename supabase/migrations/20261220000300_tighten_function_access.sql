-- Postgres lets PUBLIC execute new functions, so revoking from anon alone did nothing.
-- Trigger functions: nobody calls them directly.
revoke execute on function public.handle_new_user()     from public, anon, authenticated;
revoke execute on function public.handle_deleted_user() from public, anon, authenticated;
revoke execute on function public.sync_player_name()    from public, anon, authenticated;
revoke execute on function public.log_score_edit()      from public, anon, authenticated;
-- RPCs for signed-in players only.
revoke execute on function public.create_group(text, text) from public, anon;
revoke execute on function public.accept_invite(text)      from public, anon;
revoke execute on function public.claim_guest(uuid)        from public, anon;
revoke execute on function public.search_players(text)     from public, anon;
grant execute on function public.create_group(text, text) to authenticated;
grant execute on function public.accept_invite(text)      to authenticated;
grant execute on function public.claim_guest(uuid)        to authenticated;
grant execute on function public.search_players(text)     to authenticated;
-- The RLS helpers (my_player_id, is_group_member, can_see_round, ...) stay callable:
-- policies run them as the caller, and they only answer about the caller.
-- get_shared_round stays public on purpose: it powers share links.
