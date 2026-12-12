import { z } from "zod";

export const proposalOperationSchema = z.enum(["add_scope_items", "add_deliverables", "prepare_change_request"]);
export type ProposalOperation = z.infer<typeof proposalOperationSchema>;

const scopePayload = z.object({
  items: z.array(z.object({ title: z.string().trim().min(1).max(240), in_scope: z.boolean() })).min(1).max(20),
});
const deliverablePayload = z.object({
  items: z.array(z.object({ title: z.string().trim().min(1).max(240), description: z.string().trim().max(4000).optional() })).min(1).max(20),
});
const changePayload = z.object({
  description: z.string().trim().min(3).max(4000),
  classification: z.enum(["unclassified", "in_scope", "out_of_scope"]),
  extra_fee: z.number().min(0).max(9_999_999_999).nullable().optional(),
  extra_days: z.number().int().min(0).max(3650).nullable().optional(),
});

export const proposalPayloadSchema = z.union([scopePayload, deliverablePayload, changePayload]);
export type ProposalPayload = z.infer<typeof proposalPayloadSchema>;

export function validateProposalPayload(operation: ProposalOperation, payload: unknown): ProposalPayload {
  if (operation === "add_scope_items") return scopePayload.parse(payload);
  if (operation === "add_deliverables") return deliverablePayload.parse(payload);
  return changePayload.parse(payload);
}

export const proposalDraftSchema = z.object({
  operation: proposalOperationSchema,
  title: z.string().trim().min(1).max(160),
  rationale: z.string().trim().max(4000),
  scope_items: z.array(z.object({ title: z.string(), in_scope: z.boolean() })).max(20),
  deliverables: z.array(z.object({ title: z.string(), description: z.string() })).max(20),
  change_request: z.object({
    description: z.string(), classification: z.enum(["unclassified", "in_scope", "out_of_scope"]),
    extra_fee: z.number().nullable(), extra_days: z.number().int().nullable(),
  }),
});

export type ProposalDraft = z.infer<typeof proposalDraftSchema>;

export function draftToPayload(draft: ProposalDraft): ProposalPayload {
  if (draft.operation === "add_scope_items") return validateProposalPayload(draft.operation, { items: draft.scope_items });
  if (draft.operation === "add_deliverables") return validateProposalPayload(draft.operation, { items: draft.deliverables });
  return validateProposalPayload(draft.operation, draft.change_request);
}

export function proposalFieldSummary(operation: ProposalOperation, payload: ProposalPayload) {
  if (operation === "prepare_change_request") {
    const change = payload as z.infer<typeof changePayload>;
    return [
      { label: "Description", value: change.description },
      { label: "Classification", value: change.classification.replaceAll("_", " ") },
      { label: "Extra fee", value: change.extra_fee == null ? "Not set" : String(change.extra_fee) },
      { label: "Extra days", value: change.extra_days == null ? "Not set" : String(change.extra_days) },
    ];
  }
  return (payload as { items: { title: string; in_scope?: boolean; description?: string }[] }).items.map((item, index) => ({
    label: `${operation === "add_scope_items" ? "Scope item" : "Deliverable"} ${index + 1}`,
    value: `${item.title}${operation === "add_scope_items" ? ` — ${item.in_scope ? "in scope" : "out of scope"}` : item.description ? ` — ${item.description}` : ""}`,
  }));
}
