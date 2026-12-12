export type ProductGuideEntry = {
  id: string;
  title: string;
  keywords: string[];
  body: string;
  destination: string;
};

/** Reviewed product knowledge. Keep this aligned with the actual app routes and limitations. */
export const PRODUCT_GUIDE: ProductGuideEntry[] = [
  {
    id: "projects:create",
    title: "Create and edit a project",
    keywords: ["create", "new", "project", "edit", "onboarding", "start"],
    body: "Open Projects, choose New project, and enter the project and client names. Add a brief summary, due date, revision allowance, scope items and deliverables. You can later open Edit project details on the project page. Private notes, budget and client email stay in the owner workspace.",
    destination: "/projects/new",
  },
  {
    id: "scope:checklist",
    title: "Record scope and exclusions",
    keywords: ["scope", "creep", "include", "exclude", "checklist", "requirements"],
    body: "On the project page, open Scope. Add each inclusion and mark likely extras as explicitly out of scope. Check off included work as it is completed. Scope reports provide a printable record. The app does not decide whether a request is legally covered by your agreement.",
    destination: "/dashboard",
  },
  {
    id: "deliverables:review",
    title: "Send deliverables for client review",
    keywords: ["deliverable", "approval", "approve", "review", "submit", "client", "link"],
    body: "Add deliverables on the project page. Choose Send for review when an item is ready, then copy the client link. The token-gated page exposes only that project's safe review fields. A client can approve an item or request a revision. Disabling the link blocks further access.",
    destination: "/dashboard",
  },
  {
    id: "revisions:allowance",
    title: "Track revisions and allowance",
    keywords: ["revision", "round", "allowance", "feedback", "changes", "limit"],
    body: "Open Revisions on the project and log the request, optionally linked to a deliverable. Every logged request counts toward the displayed allowance. Going over the allowance is a prompt to discuss a change, not an automatic fee or legal determination.",
    destination: "/dashboard",
  },
  {
    id: "changes:requests",
    title: "Prepare and decide a change request",
    keywords: ["change", "request", "extra", "out of scope", "fee", "days", "accept", "decline"],
    body: "Open Changes on the project and record the request, its classification and any agreed fee or time adjustment. It starts pending. Explicitly accept or decline it before treating extra work as agreed. Ask Shield proposals can prepare a pending request, but cannot accept it for you or the client.",
    destination: "/dashboard",
  },
  {
    id: "intelligence:heuristics",
    title: "Use Project Intelligence",
    keywords: ["intelligence", "risk", "analysis", "gap", "deadline", "insight", "resolved"],
    body: "Project Intelligence uses deterministic rules over stored scope, deliverables, revisions, change requests and dates. It is heuristic analysis, not an LLM assessment. Open each finding for its evidence and suggested action, then dismiss or mark it resolved. A client-safe report excludes internal-only findings.",
    destination: "/dashboard",
  },
  {
    id: "reports:print",
    title: "Print project and intelligence reports",
    keywords: ["report", "print", "pdf", "export", "closeout", "client-safe"],
    body: "Use Report on a project for scope or closeout views, or Client-safe report from Project Intelligence. Use the browser's print command to print or save as PDF. Private notes, budget and client email are excluded from client-safe projections.",
    destination: "/dashboard",
  },
  {
    id: "ask:privacy",
    title: "Ask Shield context and privacy",
    keywords: ["ask", "shield", "assistant", "privacy", "context", "conversation", "archive", "delete"],
    body: "Ask Shield conversations are private to the signed-in owner and saved to the account. A conversation can be general or tied to one selected project. Project context excludes client email, budget, private notes and share tokens. Rename, archive or delete conversations from Ask Shield. Uploaded documents are not supported yet.",
    destination: "/ask",
  },
  {
    id: "proposals:approval",
    title: "Review Ask Shield proposals",
    keywords: ["proposal", "draft", "approve", "apply", "reject", "edit", "write", "confirmation"],
    body: "Ask Shield can draft scope items, deliverables or a pending change request for the conversation's selected project. Review the exact target and fields, edit if needed, then approve. Applying is a separate action. Applied history and saved record IDs remain visible. Rejection never changes project records.",
    destination: "/ask",
  },
  {
    id: "community:privacy",
    title: "Share safely with Shield Community",
    keywords: ["community", "share", "redact", "post", "publish", "solution"],
    body: "Community sharing is opt-in. Only the exact edited text confirmed in the redaction preview is published. Project records, files, private notes, budgets, client emails and share tokens are never attached automatically. Community suggestions are unverified peer advice and can only become owner-reviewed project proposals.",
    destination: "/community",
  },
  {
    id: "demo:local",
    title: "Understand demo mode",
    keywords: ["demo", "sample", "local", "offline", "browser"],
    body: "Demo mode is labelled and stores sample project changes only in this browser. It does not save to a signed-in account. Ask Shield's demo provides static product-guide help, not generated AI answers, and Community publishing is unavailable.",
    destination: "/dashboard",
  },
  {
    id: "limits:billing",
    title: "Current product limits",
    keywords: ["whop", "payment", "membership", "price", "subscription", "upload", "file", "pdf", "screenshot", "integration"],
    body: "Whop checkout, membership entitlement syncing and payment webhooks are not connected. Prices remain unconfirmed. Ask Shield does not currently process uploads, PDFs or screenshots. No external outreach, scraping or custom model training is performed. AI answers can be wrong; verify records and decisions.",
    destination: "/whop-setup",
  },
];

export function searchProductGuide(question: string, limit = 3) {
  const terms = question.toLowerCase().match(/[a-z0-9]+/g) ?? [];
  return PRODUCT_GUIDE.map((entry) => {
    const haystack = `${entry.title} ${entry.body} ${entry.keywords.join(" ")}`.toLowerCase();
    const score = terms.reduce((total, term) => total + (haystack.includes(term) ? (entry.keywords.some((keyword) => keyword.includes(term)) ? 3 : 1) : 0), 0);
    return { entry, score };
  }).filter((item) => item.score > 0).sort((a, b) => b.score - a.score).slice(0, limit).map((item) => item.entry);
}

export function productGuideContext() {
  return PRODUCT_GUIDE.map(({ id, title, body, destination }) => ({ id, title, body, destination }));
}
