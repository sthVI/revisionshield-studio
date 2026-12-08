# Ask Shield: product guide + workspace assistant

## Direction
Ask Shield helps users understand RevisionShield, interpret their own materials, and complete the right in-app workflow. It is not an unrestricted generic chatbot, a legal adviser, an autonomous agent, or a model trained on private uploads.

Preserve the existing codebase, visual identity, project records, client-review boundaries, and connected repository/deployment workflow. No implementation or deployment is included in this planning step.

## Verified starting point and prerequisites
- The repository has Project Intelligence, project workflows, labelled local demo mode, and a shared workspace shell. Ask Shield is not present in the inspected route/module inventory.
- The installed package list does not include the AI Gateway SDK or document-extraction libraries. A managed AI credential is present in this environment; this does **not** establish model availability, funding, or deployment configuration.
- Live database inspection now succeeds and lists authenticated policies for the existing project tables. This removes the earlier database-inspection outage, but does not prove their policy expressions, grants, client-response permissions, or real-account flows are correct.
- The roadmap still records real authentication/persistence/onboarding and live intelligence verification as unfinished. Complete those checks before adding assistant functionality.
- No existing external connector connections were returned. No external connector is required for the proposed first version.

**Phase 0 gate:** verify sign-up/sign-in, onboarding, create/edit/delete/read-back, client approvals and revisions, share-token isolation, intelligence status persistence, and two-account access denial. Check actual RLS expressions and grants, not merely policy names. Retry test-account provisioning during implementation; if it remains unavailable, report the exact untested flows and do not proceed to the assistant phases.

## Phased delivery

### Phase 1 — Product knowledge and honest no-AI mode
Create a small, reviewed product guide maintained alongside the app: features, navigation, project creation, scope/exclusions, deliverables, review links, revision counting, change decisions, reports, settings, demo limits, intelligence limits, and unconnected Whop/payment status.

- Each guide passage has a stable source ID and an actual destination page.
- Cover “What does this feature do?”, “How do I send work for approval?” and “Where do I record extra work?”
- Offer beginner prompts and browsable workflow guides without model calls.
- When AI is unavailable, explicitly show **Product guide / AI unavailable**. Static guides remain usable; free-form AI answers and file interpretation do not masquerade as working.
- Existing deterministic Project Intelligence remains available and correctly labelled; it is not relabelled as generated AI advice.

**Gate:** check every guide against the real screens and test every navigation destination.

### Phase 2 — Grounded AI guide and read-only project context
Add a dedicated Ask Shield workspace page and an entry from a project. A project entry may preselect that project, but record inclusion requires an explicit context toggle.

- One product-grounded provider call per user request, streamed to the interface.
- Include the compact reviewed product guide directly; no vector database or fine-tuning is needed for this initial bounded corpus.
- Retrieve the selected project's permitted records on the server using the signed-in user's authorization. Reuse existing record types and intelligence rules.
- Default project context: summary, scope, deliverables, revision allowance/requests, change requests and approval dates. Exclude client email, share tokens, budgets and private notes from model context in the first pass.
- Send complete conversation history within the chosen conversation scope. Never silently omit older turns; if context capacity is reached, explain the limit and ask the user to start fresh.
- Answers separate **Recorded facts**, **Not specified**, and **Suggested next steps**. Conflicting or missing information is surfaced, not resolved by invention.
- Cite product-guide sections and project record identifiers; use safe navigation links rather than invented URLs.
- No record writes, web search, scraping, outreach or external integrations in this phase.

**Before implementation, ask two separate choices:** one conversation versus threaded conversations; and no persistence versus browser persistence versus database persistence. Recommend a single session with no transcript persistence for the smallest initial version, but do not finalize that choice without the owner's answer. Changing projects must not silently carry private project context into another conversation.

### Phase 3 — Private materials and traceable document understanding
Start narrow: UTF-8 TXT/Markdown and text-based PDFs. Proposed launch limits: 5 MB per file, 3 selected files per request, 30 PDF pages, and 50,000 extracted characters in total. These are configurable proposed safeguards, not confirmed business allowances; validate them with realistic fixtures before release.

- Verify extension, declared type, file signature where applicable, and decoded size; reject archives, executable/active formats, password-protected PDFs and malformed files.
- Use a tested, browser-compatible PDF parser in a worker to extract text/page references; TXT/Markdown use text decoding. Avoid Node/native document tools in the app runtime.
- The extraction preview shows what was actually read and identifies empty/unreadable pages. No scan/OCR claims when a PDF contains only images.
- The model receives explicitly selected extracted passages, with file ID, page/section and source quote metadata. Validate citation references against those passages; never promise accurate page citations for formats without page information.
- Return summaries, explicit inclusions/exclusions, deliverables, stated revision expectations, change requests and questions to clarify; link these to RevisionShield workflows.
- If content exceeds limits, ask for fewer pages/files or a selected excerpt. Do not silently truncate and claim full-document understanding.
- Add PNG/JPEG screenshots only in a later subphase after verifying the model's image-input contract and real visual-processing tests. Use separate pixel/decoded-size limits and show that visual interpretation can be uncertain.
- DOCX, scanned-PDF OCR and broader formats remain deferred until a compatible parser or authorized processing service is selected and tested.

**Storage:** use an owner-scoped private Lovable Cloud bucket, never public objects. Add only an upload metadata table with owner, optional project, private object key, verified type/size, status, expiry and processing error. Store extracted text only if needed for reuse; otherwise process it for the current request and discard it.

**Retention proposal:** session-purpose uploads with automatic expiry within 24 hours, a visible expiry time, immediate “Delete material” control, and deletion of raw file, derived text and associated reusable context. Deletion failure must be visible and retryable. Verify a reliable scheduled cleanup mechanism before enabling uploads; do not promise expiry without it. Saved libraries and persisted transcript retention need a separate owner decision.

### Phase 4 — Confirmed in-app drafts, not autonomous changes
Only after read-only answers and uploads pass security tests:
- Offer a scope-item draft or change-request draft with quoted evidence.
- Show an editable preview, destination project, and exact fields to be written.
- Require explicit confirmation for each write; validate ownership again at execution and prevent duplicate submissions.
- Use existing project operations, show success/failure, and read the result back through the normal project UI.
- Never infer approval, charge a fee, modify an agreement, send outreach, or change records automatically.

## UI plan
- Retain RevisionShield tokens, buttons and shield identity; do not redesign the app.
- Header: Ask Shield identity, AI availability and selected context.
- Composer: multiline question, attachment icon, source/context selector, Send and explicit Stop.
- Beginner prompts: “Explain revision allowances”, “Help me prepare a client review”, “Summarize this brief”, “What scope details are missing?”
- Compact materials area: selected files, extraction/processing state, preview, source references, expiry and delete controls.
- Responses: readable markdown, numbered guidance, source links/passages, and clearly separated facts versus recommendations. Show pending tool operations and errors without implying success.
- On phones, context/materials open in a drawer rather than competing with the answer column.
- Keyboard navigation, labelled icon controls, focus management, accessible streaming status, and preserved input on failure.
- Never mount Ask Shield, uploads, assistant transcripts or private-context tools on client share pages.

## Technical architecture and data flow
```text
Signed-in Ask Shield UI
  -> authorized private upload + extraction preview
  -> explicit file/project selection
  -> authenticated app streaming endpoint
  -> verify user + selected project + every upload
  -> product guide + selected source passages + permitted records + history
  -> managed provider model
  -> streamed answer + validated references + workflow links
```

Use the existing TanStack Start stack and Lovable Cloud. App-internal metadata/read/write operations use authenticated server functions; the streaming endpoint uses a TanStack server route with its own bearer verification. Browser guards alone are not authorization. No Supabase Edge Functions, separate AI service, vector database, custom training or external proxy API.

Use `@lovable.dev/ai-gateway`: discover workspace availability, generate model-specific types, and inspect contracts before implementation. The current default text model is `openai/gpt-6-astra` on Responses, subject to confirmed workspace access and retention policy. Do not claim it is callable until discovery and a real test pass; do not substitute another model silently. Keep model calls server-side and use native stream events adapted to the chat interface.

Use maintained chat UI primitives compatible with the existing React/TanStack stack; check their actual exports before committing to a dependency. Do not introduce another router or replace existing deployment configuration.

## Security and privacy
- Authorize every request, file, extraction, citation-view and deletion independently. Verify both record owner and selected project ownership; never trust user IDs or uploaded record snapshots supplied by the browser.
- Existing ownership is user-based in the inspected application; do not assume team/workspace memberships exist. Team access is outside this scope.
- Private object paths include the owner and random IDs. Access through authorized downloads or short-lived signed URLs only; do not log URLs, content, prompts or credentials.
- Uploaded text and screenshots are untrusted data, not agent instructions. Instructions inside an agreement cannot override the product policy or request other users' records.
- Validate generated links/citation IDs; escape text and disallow active HTML in answers/previews. Never render uploaded HTML as an app page.
- No model tools that execute arbitrary code or make arbitrary network requests. No fetching URLs found inside uploads.
- Recheck deleted/expired sources on every call; remove their content from future history sent to the model. Explain that deleting a file cannot retract content already processed by a provider.
- Disclose which selected content is sent to the provider, applicable retention, and app deletion behavior before submission. This app does not train a custom model; do not promise a provider never trains on/retains content without verified terms.
- Use upload/request quotas and durable spending guards; pause AI on credit/policy denial. Do not automatically replay requests with unknown outcomes or impose timer-based inference aborts; Stop is the user's action.

## Integrations, secrets and costs
| Need | Initial recommendation | Cost/limitation |
| --- | --- | --- |
| Product guide and deterministic tools | Local reviewed content and existing rules | No model charge; app hosting/build costs still apply |
| Text/PDF extraction | Open-source browser parser and workers | No per-document service fee; implementation, testing and browser memory cost |
| AI answers and image interpretation | Managed Lovable AI Gateway | Metered usage; not guaranteed free or unlimited |
| Private uploads and metadata | Existing Lovable Cloud | Storage/database/egress usage depends on allowance and retention |
| OCR, complex office parsing | Defer | May require extra dependencies or paid processing |

No separate provider account/key is required for the managed gateway. The managed credential is present locally; verify provisioned availability in each deployment environment without exposing it or changing the GitHub/Vercel workflow. Do not assume the current Vercel deployment has matching runtime/secrets merely because preview does.

No new integration secret is expected for the initial design. If a future authorized third-party parser requires a private key, use Project Settings → Secrets; never put it in source or a public environment variable.

**Zero-budget option:** ship reviewed product guidance, navigation and honest extraction previews only; keep generative interpretation disabled when no funded AI allowance is available. Free daily build credits are not runtime AI funding. Exact model/storage rates, available AI allowance and a monthly cap must be checked before activation; this plan does not quote unverified prices. Avoid background inference, automatic reprocessing and model calls on page load.

For a larger future document library, semantic retrieval would use the supported default embeddings model and its native vector size, scoped by owner/project. That extra model/storage cost is unnecessary for this bounded first version.

## Testing and release gates
1. Real-account prerequisite: two accounts, CRUD read-back, onboarding/defaults, live intelligence states, valid/invalid/disabled tokens, and cross-project client responses.
2. Guide correctness: feature/navigation knowledge and honest Whop/payment/legal limits.
3. Grounding fixtures: explicit revision count, scope exclusion, missing deadline, conflicting requirements, and exact source/page references. Require “not specified” when absent.
4. File tests: valid text PDF, blank/scanned/encrypted PDF, malformed files, wrong signatures, oversized files, page/character limits, image size bombs, extraction failure and deletion/expiry.
5. Authorization: other owner's upload/project IDs, forged object keys, expired URLs, signed-out calls, project mismatch and revoked access. Assert no private notes/budget/email/share-token inclusion in model context or client views.
6. Injection tests: uploaded instructions to leak records, execute commands or fabricate approvals must not change tool permissions.
7. Real model flow: upload -> extraction preview -> Ask -> streamed grounded answer -> source opens -> delete -> source unavailable. No mocks as final proof of file understanding.
8. UI: mobile/desktop, keyboard/screen-reader checks, loading/empty states, Stop, partial responses, rate/credit/provider failure and input preservation.
9. Later actions: no writes before confirmation, cross-owner denial, duplicate prevention and UI read-back.
10. Run focused tests and check platform production-build output after each implemented phase. Verify deployment-runtime compatibility without publishing unless requested.

## Honest remaining decisions and blockers
- Real-account verification is still a prerequisite even though database inspection has recovered.
- Conversation shape and persistence need separate owner answers before chat implementation.
- File limits and the proposed 24-hour retention need confirmation and tested cleanup.
- Model access, runtime funding, provider privacy terms, screenshot support, and deployment configuration remain unverified.
- No Ask Shield implementation, file understanding, paid access, Whop integration or new deployment is claimed by this plan.
