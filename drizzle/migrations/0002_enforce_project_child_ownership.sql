CREATE OR REPLACE FUNCTION public.validate_project_child() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE owner_id uuid;
BEGIN
 SELECT user_id INTO owner_id FROM public.projects WHERE id=NEW.project_id;
 IF owner_id IS NULL OR NEW.user_id IS DISTINCT FROM owner_id THEN RAISE EXCEPTION 'Project record ownership mismatch'; END IF;
 IF TG_TABLE_NAME='revisions' THEN
  IF NEW.deliverable_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.deliverables WHERE id=NEW.deliverable_id AND project_id=NEW.project_id AND user_id=NEW.user_id) THEN RAISE EXCEPTION 'Revision deliverable must belong to the same project'; END IF;
 END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.validate_project_child() FROM PUBLIC, anon, authenticated;
CREATE TRIGGER validate_scope_project BEFORE INSERT OR UPDATE ON public.scope_items FOR EACH ROW EXECUTE FUNCTION public.validate_project_child();
CREATE TRIGGER validate_deliverable_project BEFORE INSERT OR UPDATE ON public.deliverables FOR EACH ROW EXECUTE FUNCTION public.validate_project_child();
CREATE TRIGGER validate_revision_project BEFORE INSERT OR UPDATE ON public.revisions FOR EACH ROW EXECUTE FUNCTION public.validate_project_child();
CREATE TRIGGER validate_change_project BEFORE INSERT OR UPDATE ON public.change_requests FOR EACH ROW EXECUTE FUNCTION public.validate_project_child();
CREATE TRIGGER validate_activity_project BEFORE INSERT OR UPDATE ON public.activities FOR EACH ROW EXECUTE FUNCTION public.validate_project_child();
ALTER POLICY "own scope" ON public.scope_items USING ((select auth.uid())=user_id AND EXISTS (SELECT 1 FROM public.projects p WHERE p.id=project_id AND p.user_id=(select auth.uid()))) WITH CHECK ((select auth.uid())=user_id AND EXISTS (SELECT 1 FROM public.projects p WHERE p.id=project_id AND p.user_id=(select auth.uid())));
ALTER POLICY "own deliverables" ON public.deliverables USING ((select auth.uid())=user_id AND EXISTS (SELECT 1 FROM public.projects p WHERE p.id=project_id AND p.user_id=(select auth.uid()))) WITH CHECK ((select auth.uid())=user_id AND EXISTS (SELECT 1 FROM public.projects p WHERE p.id=project_id AND p.user_id=(select auth.uid())));
ALTER POLICY "own revisions" ON public.revisions USING ((select auth.uid())=user_id AND EXISTS (SELECT 1 FROM public.projects p WHERE p.id=project_id AND p.user_id=(select auth.uid()))) WITH CHECK ((select auth.uid())=user_id AND EXISTS (SELECT 1 FROM public.projects p WHERE p.id=project_id AND p.user_id=(select auth.uid())));
ALTER POLICY "own change requests" ON public.change_requests USING ((select auth.uid())=user_id AND EXISTS (SELECT 1 FROM public.projects p WHERE p.id=project_id AND p.user_id=(select auth.uid()))) WITH CHECK ((select auth.uid())=user_id AND EXISTS (SELECT 1 FROM public.projects p WHERE p.id=project_id AND p.user_id=(select auth.uid())));
ALTER POLICY "own activities select" ON public.activities USING ((select auth.uid())=user_id AND EXISTS (SELECT 1 FROM public.projects p WHERE p.id=project_id AND p.user_id=(select auth.uid())));
ALTER POLICY "own activities insert" ON public.activities WITH CHECK ((select auth.uid())=user_id AND EXISTS (SELECT 1 FROM public.projects p WHERE p.id=project_id AND p.user_id=(select auth.uid())));
CREATE INDEX IF NOT EXISTS scope_items_owner_project_idx ON public.scope_items(user_id,project_id);
CREATE INDEX IF NOT EXISTS deliverables_owner_project_idx ON public.deliverables(user_id,project_id);
CREATE INDEX IF NOT EXISTS revisions_owner_project_idx ON public.revisions(user_id,project_id);
CREATE INDEX IF NOT EXISTS change_requests_owner_project_idx ON public.change_requests(user_id,project_id);
CREATE INDEX IF NOT EXISTS activities_owner_project_idx ON public.activities(user_id,project_id);