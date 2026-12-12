CREATE TABLE public.ask_conversations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  project_id uuid REFERENCES public.projects(id) ON DELETE CASCADE,
  title text NOT NULL CHECK (char_length(title) BETWEEN 1 AND 100),
  archived_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.ask_conversations TO authenticated;
GRANT ALL ON public.ask_conversations TO service_role;
ALTER TABLE public.ask_conversations ENABLE ROW LEVEL SECURITY;
CREATE POLICY "own ask conversations" ON public.ask_conversations FOR ALL TO authenticated
USING ((select auth.uid()) = user_id AND (project_id IS NULL OR EXISTS (SELECT 1 FROM public.projects p WHERE p.id = project_id AND p.user_id = (select auth.uid()))))
WITH CHECK ((select auth.uid()) = user_id AND (project_id IS NULL OR EXISTS (SELECT 1 FROM public.projects p WHERE p.id = project_id AND p.user_id = (select auth.uid()))));
CREATE INDEX ask_conversations_owner_updated_idx ON public.ask_conversations(user_id, updated_at DESC);
CREATE INDEX ask_conversations_project_idx ON public.ask_conversations(project_id);

CREATE TABLE public.ask_messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  conversation_id uuid NOT NULL REFERENCES public.ask_conversations(id) ON DELETE CASCADE,
  user_id uuid NOT NULL,
  role text NOT NULL CHECK (role IN ('user','assistant')),
  content text NOT NULL CHECK (char_length(content) <= 50000),
  status text NOT NULL DEFAULT 'complete' CHECK (status IN ('complete','error','stopped')),
  citations jsonb NOT NULL DEFAULT '[]'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.ask_messages TO authenticated;
GRANT ALL ON public.ask_messages TO service_role;
ALTER TABLE public.ask_messages ENABLE ROW LEVEL SECURITY;
CREATE POLICY "own ask messages" ON public.ask_messages FOR ALL TO authenticated
USING ((select auth.uid()) = user_id AND EXISTS (SELECT 1 FROM public.ask_conversations c WHERE c.id = conversation_id AND c.user_id = (select auth.uid())))
WITH CHECK ((select auth.uid()) = user_id AND EXISTS (SELECT 1 FROM public.ask_conversations c WHERE c.id = conversation_id AND c.user_id = (select auth.uid())));
CREATE INDEX ask_messages_conversation_created_idx ON public.ask_messages(conversation_id, created_at, id);
CREATE INDEX ask_messages_owner_idx ON public.ask_messages(user_id);

CREATE TABLE public.project_proposals (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  project_id uuid NOT NULL REFERENCES public.projects(id) ON DELETE CASCADE,
  user_id uuid NOT NULL,
  conversation_id uuid REFERENCES public.ask_conversations(id) ON DELETE SET NULL,
  source_type text NOT NULL DEFAULT 'ask_shield' CHECK (source_type IN ('ask_shield','community')),
  source_reference jsonb NOT NULL DEFAULT '{}'::jsonb,
  operation text NOT NULL CHECK (operation IN ('add_scope_items','add_deliverables','prepare_change_request')),
  title text NOT NULL CHECK (char_length(title) BETWEEN 1 AND 160),
  rationale text NOT NULL DEFAULT '' CHECK (char_length(rationale) <= 4000),
  payload jsonb NOT NULL,
  base_updated_at timestamptz NOT NULL,
  status text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','approved','applied','rejected')),
  result jsonb,
  decided_at timestamptz,
  applied_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT ON public.project_proposals TO authenticated;
GRANT ALL ON public.project_proposals TO service_role;
ALTER TABLE public.project_proposals ENABLE ROW LEVEL SECURITY;
CREATE POLICY "own project proposals" ON public.project_proposals FOR SELECT TO authenticated
USING ((select auth.uid()) = user_id AND EXISTS (SELECT 1 FROM public.projects p WHERE p.id = project_id AND p.user_id = (select auth.uid())));
CREATE INDEX project_proposals_owner_project_idx ON public.project_proposals(user_id, project_id, created_at DESC);
CREATE INDEX project_proposals_conversation_idx ON public.project_proposals(conversation_id, created_at DESC);

CREATE OR REPLACE FUNCTION public.validate_project_proposal_payload(_operation text, _payload jsonb)
RETURNS void LANGUAGE plpgsql IMMUTABLE SET search_path = public AS $$
DECLARE item jsonb; fee numeric; days integer;
BEGIN
  IF _operation IN ('add_scope_items','add_deliverables') THEN
    IF jsonb_typeof(_payload->'items') IS DISTINCT FROM 'array' OR jsonb_array_length(_payload->'items') NOT BETWEEN 1 AND 20 THEN
      RAISE EXCEPTION 'Proposal must contain between 1 and 20 items';
    END IF;
    FOR item IN SELECT value FROM jsonb_array_elements(_payload->'items') LOOP
      IF char_length(trim(coalesce(item->>'title',''))) NOT BETWEEN 1 AND 240 THEN RAISE EXCEPTION 'Each item needs a title of 1 to 240 characters'; END IF;
      IF _operation = 'add_scope_items' AND jsonb_typeof(item->'in_scope') IS DISTINCT FROM 'boolean' THEN RAISE EXCEPTION 'Each scope item needs an in_scope boolean'; END IF;
      IF _operation = 'add_deliverables' AND char_length(coalesce(item->>'description','')) > 4000 THEN RAISE EXCEPTION 'Deliverable description is too long'; END IF;
    END LOOP;
  ELSIF _operation = 'prepare_change_request' THEN
    IF char_length(trim(coalesce(_payload->>'description',''))) NOT BETWEEN 3 AND 4000 THEN RAISE EXCEPTION 'Change request description must be 3 to 4000 characters'; END IF;
    IF coalesce(_payload->>'classification','') NOT IN ('unclassified','in_scope','out_of_scope') THEN RAISE EXCEPTION 'Invalid change classification'; END IF;
    IF _payload ? 'extra_fee' AND jsonb_typeof(_payload->'extra_fee') IS DISTINCT FROM 'null' THEN
      fee := (_payload->>'extra_fee')::numeric;
      IF fee < 0 OR fee > 9999999999 THEN RAISE EXCEPTION 'Extra fee is outside the allowed range'; END IF;
    END IF;
    IF _payload ? 'extra_days' AND jsonb_typeof(_payload->'extra_days') IS DISTINCT FROM 'null' THEN
      days := (_payload->>'extra_days')::integer;
      IF days < 0 OR days > 3650 THEN RAISE EXCEPTION 'Extra days is outside the allowed range'; END IF;
    END IF;
  ELSE
    RAISE EXCEPTION 'Unsupported proposal operation';
  END IF;
END $$;
REVOKE ALL ON FUNCTION public.validate_project_proposal_payload(text,jsonb) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.create_project_proposal(_project_id uuid, _conversation_id uuid, _source_type text, _source_reference jsonb, _operation text, _title text, _rationale text, _payload jsonb)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE uid uuid := auth.uid(); p public.projects%rowtype; id uuid;
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'not authenticated'; END IF;
  SELECT * INTO p FROM public.projects WHERE id = _project_id AND user_id = uid;
  IF NOT FOUND THEN RAISE EXCEPTION 'Project not found'; END IF;
  IF _conversation_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.ask_conversations WHERE id = _conversation_id AND user_id = uid AND project_id = _project_id) THEN RAISE EXCEPTION 'Conversation does not belong to this project'; END IF;
  IF _source_type NOT IN ('ask_shield','community') THEN RAISE EXCEPTION 'Invalid proposal source'; END IF;
  IF char_length(trim(coalesce(_title,''))) NOT BETWEEN 1 AND 160 OR char_length(coalesce(_rationale,'')) > 4000 THEN RAISE EXCEPTION 'Invalid proposal title or rationale'; END IF;
  PERFORM public.validate_project_proposal_payload(_operation, _payload);
  INSERT INTO public.project_proposals(project_id,user_id,conversation_id,source_type,source_reference,operation,title,rationale,payload,base_updated_at)
  VALUES (_project_id,uid,_conversation_id,_source_type,coalesce(_source_reference,'{}'::jsonb),_operation,trim(_title),coalesce(_rationale,''),_payload,p.updated_at) RETURNING public.project_proposals.id INTO id;
  RETURN id;
END $$;
REVOKE ALL ON FUNCTION public.create_project_proposal(uuid,uuid,text,jsonb,text,text,text,jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_project_proposal(uuid,uuid,text,jsonb,text,text,text,jsonb) TO authenticated;

CREATE OR REPLACE FUNCTION public.update_project_proposal(_proposal_id uuid, _title text, _rationale text, _payload jsonb)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE uid uuid := auth.uid(); pr public.project_proposals%rowtype; p public.projects%rowtype;
BEGIN
  SELECT * INTO pr FROM public.project_proposals WHERE id = _proposal_id AND user_id = uid FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Proposal not found'; END IF;
  IF pr.status = 'applied' THEN RAISE EXCEPTION 'Applied proposals cannot be edited'; END IF;
  SELECT * INTO p FROM public.projects WHERE id = pr.project_id AND user_id = uid;
  IF NOT FOUND THEN RAISE EXCEPTION 'Project not found'; END IF;
  IF char_length(trim(coalesce(_title,''))) NOT BETWEEN 1 AND 160 OR char_length(coalesce(_rationale,'')) > 4000 THEN RAISE EXCEPTION 'Invalid proposal title or rationale'; END IF;
  PERFORM public.validate_project_proposal_payload(pr.operation, _payload);
  UPDATE public.project_proposals SET title=trim(_title),rationale=coalesce(_rationale,''),payload=_payload,base_updated_at=p.updated_at,status='draft',result=NULL,decided_at=NULL,applied_at=NULL,updated_at=now() WHERE id=pr.id;
END $$;
REVOKE ALL ON FUNCTION public.update_project_proposal(uuid,text,text,jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.update_project_proposal(uuid,text,text,jsonb) TO authenticated;

CREATE OR REPLACE FUNCTION public.review_project_proposal(_proposal_id uuid, _decision text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE uid uuid := auth.uid(); pr public.project_proposals%rowtype;
BEGIN
  SELECT * INTO pr FROM public.project_proposals WHERE id = _proposal_id AND user_id = uid FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Proposal not found'; END IF;
  IF pr.status <> 'draft' OR _decision NOT IN ('approve','reject') THEN RAISE EXCEPTION 'Only a draft proposal can be approved or rejected'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.projects WHERE id=pr.project_id AND user_id=uid) THEN RAISE EXCEPTION 'Project not found'; END IF;
  UPDATE public.project_proposals SET status=CASE WHEN _decision='approve' THEN 'approved' ELSE 'rejected' END,decided_at=now(),updated_at=now() WHERE id=pr.id;
END $$;
REVOKE ALL ON FUNCTION public.review_project_proposal(uuid,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.review_project_proposal(uuid,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.apply_project_proposal(_proposal_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE uid uuid := auth.uid(); pr public.project_proposals%rowtype; p public.projects%rowtype; item jsonb; pos integer; inserted jsonb; change_id uuid;
BEGIN
  SELECT * INTO pr FROM public.project_proposals WHERE id = _proposal_id AND user_id = uid FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Proposal not found'; END IF;
  IF pr.status = 'applied' THEN RETURN pr.result; END IF;
  IF pr.status <> 'approved' THEN RAISE EXCEPTION 'Approve the proposal before applying it'; END IF;
  SELECT * INTO p FROM public.projects WHERE id=pr.project_id AND user_id=uid FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Project not found'; END IF;
  IF p.updated_at IS DISTINCT FROM pr.base_updated_at THEN RAISE EXCEPTION 'Project changed after this proposal was prepared. Edit and approve it again.'; END IF;
  PERFORM public.validate_project_proposal_payload(pr.operation, pr.payload);
  IF pr.operation = 'add_scope_items' THEN
    SELECT coalesce(max(position),-1)+1 INTO pos FROM public.scope_items WHERE project_id=p.id;
    WITH rows AS (
      INSERT INTO public.scope_items(project_id,user_id,title,in_scope,done,position)
      SELECT p.id,uid,trim(value->>'title'),(value->>'in_scope')::boolean,false,pos+ordinality-1 FROM jsonb_array_elements(pr.payload->'items') WITH ORDINALITY AS t(value,ordinality)
      RETURNING id,title,in_scope,done,position
    ) SELECT jsonb_agg(jsonb_build_object('id',id,'title',title,'in_scope',in_scope,'done',done,'position',position) ORDER BY position) INTO inserted FROM rows;
  ELSIF pr.operation = 'add_deliverables' THEN
    SELECT coalesce(max(position),-1)+1 INTO pos FROM public.deliverables WHERE project_id=p.id;
    WITH rows AS (
      INSERT INTO public.deliverables(project_id,user_id,title,description,status,position)
      SELECT p.id,uid,trim(value->>'title'),nullif(trim(coalesce(value->>'description','')),''),'pending',pos+ordinality-1 FROM jsonb_array_elements(pr.payload->'items') WITH ORDINALITY AS t(value,ordinality)
      RETURNING id,title,description,status,position
    ) SELECT jsonb_agg(jsonb_build_object('id',id,'title',title,'description',description,'status',status,'position',position) ORDER BY position) INTO inserted FROM rows;
  ELSE
    INSERT INTO public.change_requests(project_id,user_id,description,classification,extra_fee,extra_days,status)
    VALUES (p.id,uid,trim(pr.payload->>'description'),pr.payload->>'classification',nullif(pr.payload->>'extra_fee','')::numeric,nullif(pr.payload->>'extra_days','')::integer,'pending') RETURNING id INTO change_id;
    SELECT jsonb_build_array(jsonb_build_object('id',change_id,'description',description,'classification',classification,'extra_fee',extra_fee,'extra_days',extra_days,'status',status)) INTO inserted FROM public.change_requests WHERE id=change_id;
  END IF;
  INSERT INTO public.activities(project_id,user_id,actor,message) VALUES (p.id,uid,'you','Applied approved proposal: ' || pr.title);
  UPDATE public.projects SET updated_at=now() WHERE id=p.id;
  UPDATE public.project_proposals SET status='applied',result=jsonb_build_object('proposal_id',pr.id,'operation',pr.operation,'records',coalesce(inserted,'[]'::jsonb)),applied_at=now(),updated_at=now() WHERE id=pr.id RETURNING result INTO inserted;
  RETURN inserted;
END $$;
REVOKE ALL ON FUNCTION public.apply_project_proposal(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.apply_project_proposal(uuid) TO authenticated;