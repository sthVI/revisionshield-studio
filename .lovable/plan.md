# Ask Shield + Community Shield implementation plan

## Scope and verified current state
Preserve the existing RevisionShield design, TanStack/React architecture, connected GitHub/Vercel workflow and project data. Do not change pricing, subscriptions or unrelated screens. This is a plan only; no application code, schema or deployments have been changed.

**Implemented in inspected code:** project creation/editing/deletion, scope, deliverables, revision logs, change-request decisions, activity, token-gated client review, reports, settings, local demo storage, and deterministic Project Intelligence with resolved/dismissed states. Reuse `ProjectBundle`, existing project operations, analysis rules, UI tokens/buttons and the shared workspace shell. Code presence is not fresh end-to-end verification.

**Missing:** Ask Shield routes and server AI calls, project-change proposals, Community Shield routes/feed/posts/comments/helpful marks/accepted solutions/reporting/moderation, upload handling, and community roles. The installed dependencies do not yet include the AI Gateway SDK. The live public-table inventory contains only the eight existing project/profile/intelligence tables.

**Verified security baseline:** live inspection confirms RLS enabled on all eight existing tables. Projects are owner-scoped. Intelligence states check both row owner and parent-project owner. Other project-child policies generally check only their own `user_id`, not parent ownership. Existing server-function bearer attachment and CSRF middleware are registered; the workspace UI gate is not itself server authorization. The saved client-review RPC selects explicit safe fields for one token-selected project and checks deliverable membership before responses.

**Not yet verified this turn:** real-account workflows, grants, live RPC bodies versus saved migrations, model availability/funding, current deployment configuration, and rendered mobile/accessibility behavior. The roadmap records unfinished real-account verification; do not treat earlier tool failures as current outages without retrying.

## 1. Verification and security gate
Before implementing either module:
- Verify real sign-in, onboarding, project CRUD read-back, intelligence persistence and client-review flow with two test accounts.
- Read live grants, RPC definitions and child-table constraints. Test whether a user can attach their own child row to another user's project; harden parent/child ownership and revision-deliverable/project consistency if that test or inspection confirms a gap. Preserve existing privacy and legitimate workflows.
- Exercise invalid/disabled tokens, wrong-project deliverables and anonymous direct reads. Never add assistant/community fields to the client-review projection.
- Check production-build signals and deployment-runtime compatibility without replacing deployment configuration.

Stop at this gate and report exactly what is unverified if real-account access remains blocked.

## 2. Shared reviewable proposal foundation
Add an owner-only proposal table, without replacing existing change requests. Store project/owner, source type (Ask Shield or community solution), source references, a validated allowlisted draft operation, evidence/rationale, proposed fields, base record version, state and timestamps.

**Small initial operation set:** add scope items, add deliverables, or prepare a pending change request. No automatic budget edits, approvals, deletion, client responses or external activity.

Flow: **Draft → owner edits/reviews → explicit Approve and apply → Applied**, or Reject. An approved proposal is not client approval or agreement to fees.

- Enforce owner AND parent-project ownership on all reads/writes.
- Apply through one authenticated operation that revalidates permissions, current data and approved payload, then atomically writes the existing project record, marks the proposal applied and logs activity.
- Use a transaction/idempotency constraint to prevent double application. Stale proposals require a refreshed preview and renewed approval. Editing an approved draft invalidates approval.
- Clients and moderators cannot approve project proposals. No direct browser update of approval/applied state that bypasses validation.

## 3. Ask Shield: selected-project guide and assistant
Add an authenticated Ask Shield page with an explicit project selector and entry from project/intelligence pages. Require a selected project owned by the caller for every AI request; never infer authorization from a browser-supplied user ID or project snapshot.

- Maintain a compact reviewed RevisionShield guide: features, actual navigation, workflows, heuristic limits, demo behavior and unconnected payment/Whop status.
- Server loads permitted records for that one project and combines them with the guide and the current conversation. Exclude client email, budget, private notes and share tokens from initial model context. Switching projects starts a fresh context; no cross-project transcript bleed.
- Use real provider-backed streamed AI through the managed Gateway SDK. Discover workspace availability, generate types, inspect contracts and test the supported default before claiming functionality. No secrets or SDK inference in browser code, no fine-tuning, no fake responses.
- Answers distinguish recorded facts, missing information, assumptions and suggested next steps; cite known record/source IDs and link to real workflows.
- Assistant tools may read allowlisted context and create a **draft proposal only**. They cannot execute the apply operation. Show editable proposal cards with evidence and explicit owner confirmation.
- Show loading, partial output, Stop and recoverable errors; preserve user input. Do not replay ambiguous failures automatically.

**Before chat UI implementation, ask separately:** single versus threaded conversations; and no persistence versus browser versus database persistence. Recommend one session per selected project with no saved transcript for the smallest version, but do not finalize without answers. Send complete history within its authorized scope; explain context limits instead of silently dropping turns.

**Materials follow-up:** retain the earlier document-understanding direction, but defer it from the minimum release. Add only tested text/PDF extraction with previews/page references, private owner/project-authorized storage, verified type/size limits, deletion/expiry and privacy disclosure. Scans, OCR and screenshots remain disabled until actual processing is supported and tested. Uploads and their raw/extracted text never enter Community Shield. No claim that private uploads train the model.

## 4. Community Shield: authenticated, text-only first release
Assumption: community content is visible to signed-in app users only, not a public anonymous feed. No paid-access claims or subscription changes.

**UI:** feed with paginated results, title/body search, category and solved/unsolved filters, newest/helpful sorting, post creation/detail, comments, helpful toggle, accepted-solution marker, report control, and moderator queue. Reuse current UI patterns; mobile controls collapse cleanly. Each meaningful page gets a real route and metadata.

**Additive data:** community posts, comments, helpful votes, reports, moderation audit records and protected user roles. Keep community content separate from projects and profiles; do not expose profile emails or global profile reads. Use an explicitly chosen community display name.

- Authors create/edit their own posts/comments; readers see only published/nonremoved content. Authors can still read their own pending/hidden content. Moderators see moderation targets through separately authorized tools.
- One helpful vote per user per target. Post author alone selects one accepted comment belonging to that post; acceptance is a community judgment, not verified correctness. Removed comments cannot remain accepted solutions.
- Reports are private to their reporter and authorized moderators. Moderator hide/restore actions require server-side role checks and an audit trail; moderators gain no access to private projects, files, assistant histories or proposals.
- Keep roles in a separate protected role table; never profile metadata, hardcoded accounts or localStorage. Owner/admin provisioning is explicit; ordinary users cannot self-promote.
- Search/filter only permitted community rows using indexed text search and bounded pagination. No external scraping, embeddings or AI spend required for normal feed search.

### Explicit opt-in redacted sharing
Start with user-authored, text-only posts; no project imports or file attachments by default. An optional “Share a redacted question” workflow shows a separate editable preview and asks the owner to explicitly publish that exact text.

- Never serialize a project bundle or attach a project/file/share URL to the community post.
- Redact identifiers, contact details, budgets, notes, tokens and URLs from any generated candidate; block known private identifiers and show residual-risk warnings. Automatic redaction is not a guarantee: omit uncertain source passages and require final owner inspection.
- Publish a detached text snapshot only; internal provenance stays private. Later project changes never update the post automatically.
- Let the author remove shared text; explain that deletion cannot undo another reader's copy.

### Evaluate a solution for a project
The owner explicitly selects a visible community comment and one owned project. Ask Shield treats community text as untrusted advice, compares it with authorized project context, explains fit/conflicts, and creates a private proposal with source references. Nothing is applied until the project owner approves. Community authors/moderators never see the project context or resulting proposal. Recheck solution visibility/version before evaluation and application; removed/changed advice requires review.

## Security and privacy controls
- New public-schema tables need explicit grants, RLS and owner/parent policies in the same additive migration. Keep private proposals/reports/roles out of anonymous access; restrict state-changing columns/operations as well as rows.
- Use authenticated server functions for ordinary operations and a server route for AI streaming with its own bearer verification, origin/CSRF protections and private/no-store responses. Existing function middleware does not automatically secure arbitrary HTTP routes.
- Treat messages, uploads and community posts as untrusted data: no arbitrary code/network tools, no following embedded instructions, no active HTML rendering. Validate generated citations, routes and draft fields.
- Rate-limit posting, comments, reports and AI using durable guards; cap request sizes and cost exposure. Do not log private prompts/files/tokens. A moderator role is community-only authority.
- Local demo has labelled sample community/proposal data only and never writes to live storage or publishes posts. AI is unavailable in offline/local demo; show static product guidance, not simulated generated understanding. Do not use the demo flag as real authorization.

## Integrations, costs and honest blockers
Use existing Lovable Cloud, TanStack Start and managed AI Gateway; no separate provider account/key or external connector is expected. Confirm model access, deployment secret provisioning and funded runtime allowance before enabling AI. Metered AI, storage and hosting are not guaranteed free; offline guides, deterministic intelligence and normal community search require no model calls. No guessed prices or hidden new subscription work.

Open decisions: conversation shape/storage, moderator account provisioning, launch usage caps, and later file limits/retention. No new upload/public-storage service is required for the text-only minimum. No custom model training, external outreach or platform integration.

## Verification before completion
- Two-account project/proposal/community permission matrix, signed-out endpoints, forged owner/project IDs, moderator privilege escalation and private-report access.
- No project changes before approval; rejection/no-write, exact-field confirmation, stale/edited proposals, double-submit and atomic failure/read-back.
- Community post/comment CRUD, permitted search/filter/pagination, unique helpful marks, accepted-comment membership, reports, hide/restore and author access to hidden rows.
- Redaction leak fixtures: emails, names, budgets, notes, tokens, URLs and file excerpts; assert community payloads/client shares contain no private project data.
- Real AI question → evidence → proposal → owner approval → project read-back; community solution → private evaluation → proposal → confirmation. Mocks alone do not verify AI.
- Prompt injection, missing/conflicting records, credit/provider errors, local-demo isolation, phone/desktop keyboard and accessibility checks. Run focused tests and check platform production-build output after each phase; no publishing without request.

## Smallest safe implementation sequence
1. Verify real-account core flows and close confirmed authorization gaps.
2. Build and test owner-only proposals plus atomic confirmed application.
3. Wire selected-project Ask Shield with reviewed product knowledge and real streamed AI.
4. Build authenticated text-only community feed/search/posts/comments and role-checked reporting/moderation, then helpful/accepted solutions.
5. Add opt-in redacted sharing and community-solution evaluation into private proposals.
6. Verify both flows end-to-end, local demo and mobile/accessibility; consider private document uploads only afterward.

**Roadmap handoff:** after plan approval, add Community Shield, proposal approval, redacted sharing and solution evaluation to the existing roadmap before editing source. The roadmap remains unchanged in this plan-only turn.
