import { describe, expect, test } from "bun:test";
import { builtinProviders } from "@earendil-works/pi-ai/providers/all";
import { sumsModelDefaults, tutorModelDefaults } from "./tutor-models.ts";

describe("tutorModelDefaults", () => {
  const providers = builtinProviders();

  test.each(Object.entries(tutorModelDefaults))("%s: %s is in the catalog", (providerId, modelId) => {
    const provider = providers.find((p) => p.id === providerId);
    expect(provider?.getModels().map((m) => m.id)).toContain(modelId);
  });

  test("covers every provider that has chat models", () => {
    const uncovered = providers.filter((p) => p.getModels().length > 0 && !(p.id in tutorModelDefaults)).map((p) => p.id);
    expect(uncovered).toEqual([]);
  });
});

describe("sumsModelDefaults", () => {
  const providers = builtinProviders();

  test.each(Object.entries(sumsModelDefaults).flatMap(([providerId, ids]) => ids.map((id) => [providerId, id])))("%s: %s is in the catalog", (providerId, modelId) => {
    const provider = providers.find((p) => p.id === providerId);
    expect(provider?.getModels().map((m) => m.id)).toContain(modelId);
  });
});
