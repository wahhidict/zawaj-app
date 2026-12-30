-- Keep notification trigger functions private to the database trigger mechanism.
revoke all on function public.notify_mawadda_like() from public, anon, authenticated;
revoke all on function public.notify_mawadda_message() from public, anon, authenticated;
revoke all on function public.notify_mawadda_profile_visit() from public, anon, authenticated;
