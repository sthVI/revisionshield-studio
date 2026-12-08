import { beforeEach, describe, expect, it } from "vitest";
import { clientRespond, createProject, getSharedProject } from "@/lib/data";
import { loadDemoState, resetDemoState, setDemoMode } from "@/lib/demo";

beforeEach(() => { localStorage.clear(); setDemoMode(true); resetDemoState(); });

describe("Secure client review boundaries", () => {
  it("never exports private notes, budget, email or another project", async () => {
    await createProject({ name: "Other private project", client_name: "Other client", project_type: "Design", currency: "USD", included_revisions: 2, scope: [], deliverables: [] });
    const shared = await getSharedProject("demo-brightleaf-bakery-review-link-2026");
    expect(shared).not.toBeNull();
    const exported = JSON.stringify(shared);
    expect(exported).not.toContain("owner@example.com");
    expect(exported).not.toContain("Demo private note");
    expect(exported).not.toContain("2400");
    expect(exported).not.toContain("Other private project");
  });
  it("rejects invalid and disabled share tokens", async () => {
    expect(await getSharedProject("invalid-token")).toBeNull();
    const { updateProject } = await import("@/lib/data");
    await updateProject("00000000-0000-4000-8000-000000000101", { share_enabled: false });
    expect(await getSharedProject("demo-brightleaf-bakery-review-link-2026")).toBeNull();
  });
  it("rejects a response to another project's deliverable", async () => {
    const id = await createProject({ name: "Other", client_name: "Client", project_type: "Design", currency: "USD", included_revisions: 2, scope: [], deliverables: [{ title: "Other output" }] });
    const output = loadDemoState().deliverables.find((item) => item.project_id === id);
    if (!output) throw new Error("Missing test output");
    await expect(clientRespond("demo-brightleaf-bakery-review-link-2026", output.id, "approve", "Client", "")).rejects.toThrow("no longer valid");
  });
  it("requires a reviewer name and at least three revision characters", async () => {
    await expect(clientRespond("demo-brightleaf-bakery-review-link-2026", "00000000-0000-4000-8000-000000000202", "approve", " ", "")).rejects.toThrow("Enter your name");
    await expect(clientRespond("demo-brightleaf-bakery-review-link-2026", "00000000-0000-4000-8000-000000000202", "revise", "Client", "ab")).rejects.toThrow("Describe the revision");
  });
});