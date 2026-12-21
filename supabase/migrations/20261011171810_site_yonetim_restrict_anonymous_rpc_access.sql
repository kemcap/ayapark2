REVOKE EXECUTE ON FUNCTION public.site_is_staff(uuid) FROM anon, PUBLIC;
REVOKE EXECUTE ON FUNCTION public.site_can_manage(uuid) FROM anon, PUBLIC;
REVOKE EXECUTE ON FUNCTION public.site_can_view_unit(uuid) FROM anon, PUBLIC;
REVOKE EXECUTE ON FUNCTION public.site_can_view_site(uuid) FROM anon, PUBLIC;
