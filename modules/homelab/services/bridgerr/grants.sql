GRANT CONNECT ON DATABASE invidious TO bridgerr;
GRANT USAGE ON SCHEMA public TO bridgerr;

GRANT SELECT (email, password, subscriptions, watched), INSERT,
      UPDATE (email, password, token, feed_needs_update), DELETE
  ON public.users TO bridgerr;
GRANT SELECT (id, email), INSERT (id, email, issued), UPDATE (email), DELETE
  ON public.session_ids TO bridgerr;
GRANT SELECT (id, author), UPDATE (author), DELETE
  ON public.playlists TO bridgerr;
GRANT SELECT (plid), DELETE ON public.playlist_videos TO bridgerr;
