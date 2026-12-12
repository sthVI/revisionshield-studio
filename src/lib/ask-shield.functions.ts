import { createServerFn } from "@tanstack/react-start";
import { z } from "zod";
import { requireSupabaseAuth } from "@/integrations/supabase/auth-middleware";
import type { Database, Json } from "@/integrations/supabase/types";
import { proposalOperationSchema, validateProposalPayload } from "@/lib/proposals";

type AskConversation = Database["public"]["Tables"]["ask_conversations"]["Row"];
type AskMessage = Database["public"]["Tables"]["ask_messages"]["Row"];
type ProjectProposal = Database["public"]["Tables"]["project_proposals"]["Row"];
export type { AskConversation, AskMessage, ProjectProposal };

function checked<D>(result: { data: D; error: { message: string } | null }): D {
  if (result.error) throw new Error(result.error.message);
  return result.data;
}

const conversationInput = z.object({ title: z.string().trim().min(1).max(100), projectId: z.string().uuid().nullable() });

export const listAskConversations = createServerFn({ method: "GET" }).middleware([requireSupabaseAuth]).handler(async ({ context }) => {
  return checked(await context.supabase.from("ask_conversations").select("*").order("updated_at", { ascending: false }).limit(100));
});

export const createAskConversation = createServerFn({ method: "POST" }).middleware([requireSupabaseAuth]).inputValidator((input) => conversationInput.parse(input)).handler(async ({ data, context }) => {
  if (data.projectId) {
    const project = checked(await context.supabase.from("projects").select("id").eq("id", data.projectId).maybeSingle());
    if (!project) throw new Error("Project not found");
  }
  return checked(await context.supabase.from("ask_conversations").insert({ user_id: context.userId, project_id: data.projectId, title: data.title }).select("*").single());
});

export const getAskConversation = createServerFn({ method: "GET" }).middleware([requireSupabaseAuth]).inputValidator((input) => z.string().uuid().parse(input)).handler(async ({ data, context }) => {
  return checked(await context.supabase.from("ask_conversations").select("*").eq("id", data).maybeSingle());
});

export const updateAskConversation = createServerFn({ method: "POST" }).middleware([requireSupabaseAuth]).inputValidator((input) => z.object({ id: z.string().uuid(), title: z.string().trim().min(1).max(100), archived: z.boolean() }).parse(input)).handler(async ({ data, context }) => {
  checked(await context.supabase.from("ask_conversations").update({ title: data.title, archived_at: data.archived ? new Date().toISOString() : null, updated_at: new Date().toISOString() }).eq("id", data.id).eq("user_id", context.userId));
  return checked(await context.supabase.from("ask_conversations").select("*").eq("id", data.id).single());
});

export const deleteAskConversation = createServerFn({ method: "POST" }).middleware([requireSupabaseAuth]).inputValidator((input) => z.string().uuid().parse(input)).handler(async ({ data, context }) => {
  checked(await context.supabase.from("ask_conversations").delete().eq("id", data).eq("user_id", context.userId));
  return { ok: true };
});

export const listAskMessages = createServerFn({ method: "GET" }).middleware([requireSupabaseAuth]).inputValidator((input) => z.string().uuid().parse(input)).handler(async ({ data, context }) => {
  const conversation = checked(await context.supabase.from("ask_conversations").select("id").eq("id", data).maybeSingle());
  if (!conversation) throw new Error("Conversation not found");
  return checked(await context.supabase.from("ask_messages").select("*").eq("conversation_id", data).order("created_at").order("id").limit(200));
});

const proposalWriteSchema = z.object({
  projectId: z.string().uuid(), conversationId: z.string().uuid(), sourceType: z.enum(["ask_shield", "community"]),
  sourceReference: z.record(z.string(), z.unknown()).default({}), operation: proposalOperationSchema,
  title: z.string().trim().min(1).max(160), rationale: z.string().trim().max(4000), payload: z.unknown(),
});

export const createProjectProposal = createServerFn({ method: "POST" }).middleware([requireSupabaseAuth]).inputValidator((input) => proposalWriteSchema.parse(input)).handler(async ({ data, context }) => {
  const payload = validateProposalPayload(data.operation, data.payload);
  return checked(await context.supabase.rpc("create_project_proposal", {
    _project_id: data.projectId, _conversation_id: data.conversationId, _source_type: data.sourceType,
    _source_reference: data.sourceReference as Json, _operation: data.operation, _title: data.title, _rationale: data.rationale, _payload: payload as Json,
  }));
});

export const listProjectProposals = createServerFn({ method: "GET" }).middleware([requireSupabaseAuth]).inputValidator((input) => z.object({ projectId: z.string().uuid().optional(), conversationId: z.string().uuid().optional() }).parse(input)).handler(async ({ data, context }) => {
  let query = context.supabase.from("project_proposals").select("*").order("created_at", { ascending: false }).limit(100);
  if (data.projectId) query = query.eq("project_id", data.projectId);
  if (data.conversationId) query = query.eq("conversation_id", data.conversationId);
  return checked(await query);
});

export const updateProjectProposal = createServerFn({ method: "POST" }).middleware([requireSupabaseAuth]).inputValidator((input) => z.object({ id: z.string().uuid(), title: z.string().trim().min(1).max(160), rationale: z.string().trim().max(4000), payload: z.unknown(), operation: proposalOperationSchema }).parse(input)).handler(async ({ data, context }) => {
  const payload = validateProposalPayload(data.operation, data.payload);
  checked(await context.supabase.rpc("update_project_proposal", { _proposal_id: data.id, _title: data.title, _rationale: data.rationale, _payload: payload as Json }));
  return checked(await context.supabase.from("project_proposals").select("*").eq("id", data.id).single());
});

export const reviewProjectProposal = createServerFn({ method: "POST" }).middleware([requireSupabaseAuth]).inputValidator((input) => z.object({ id: z.string().uuid(), decision: z.enum(["approve", "reject"]) }).parse(input)).handler(async ({ data, context }) => {
  checked(await context.supabase.rpc("review_project_proposal", { _proposal_id: data.id, _decision: data.decision }));
  return checked(await context.supabase.from("project_proposals").select("*").eq("id", data.id).single());
});

export const applyProjectProposal = createServerFn({ method: "POST" }).middleware([requireSupabaseAuth]).inputValidator((input) => z.string().uuid().parse(input)).handler(async ({ data, context }) => {
  const result = checked(await context.supabase.rpc("apply_project_proposal", { _proposal_id: data }));
  const proposal = checked(await context.supabase.from("project_proposals").select("*").eq("id", data).single());
  return { proposal, result };
});
