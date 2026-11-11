import type { MaterialId, UnitId } from "./ids.ts";

/**
 * Everything the learner wants to learn from, in one space: the material they added, the map
 * of ideas read from it, and where the learner stands on each idea. The engine owns it and
 * sends the whole library on every change.
 */
export interface Library {
  readonly materials: readonly Material[];
  /** The map: every idea found so far, across all material. Disjoint topics are fine. */
  readonly units: readonly Unit[];
  /** What the tutor found out about the learner, per idea. Ideas not yet probed are absent. */
  readonly knowledge: Readonly<Record<UnitId, Knowledge>>;
}

/** Where the learner stands on an idea, as far as the tutor could tell. */
export type KnowledgeState = "knows" | "partly" | "not-yet";

export interface Knowledge {
  readonly state: KnowledgeState;
  /** What the tutor saw, in a sentence: "explained the 95% as a property of the method". */
  readonly evidence: string;
  /** When the tutor noted it, in milliseconds since the epoch. */
  readonly at: number;
}

export type MaterialKind = "pdf" | "text" | "image";

export interface Material {
  readonly id: MaterialId;
  /** The file name the learner gave it. */
  readonly name: string;
  readonly kind: MaterialKind;
  /** How big it is in the learner's words: "17 pages", "a picture", "4 parts". */
  readonly extent: string;
  readonly reading: Reading;
  /** Dollars the provider charged to read it so far; 0 when unknown. */
  readonly cost: number;
}

/**
 * Where reading stands. Material waits while another is read or while no model is connected,
 * and stops with a problem the learner can act on (then retry).
 */
export type Reading =
  | { readonly status: "waiting" }
  | { readonly status: "reading"; readonly at: string; readonly done: number; readonly total: number }
  | { readonly status: "read" }
  | { readonly status: "stopped"; readonly problem: string; readonly done: number; readonly total: number };

/** One teachable idea: a concept, a method, a cluster of facts, a skill. */
export interface Unit {
  readonly id: UnitId;
  readonly title: string;
  /** One or two sentences in the material's own terms. */
  readonly summary: string;
  /** The broad subject it belongs to; ideas sharing a topic form an island on the map. */
  readonly topic: string;
  /** Ideas this one builds on. */
  readonly needs: readonly UnitId[];
  /** Where it was read: the material and the spot, such as "Pages 4 to 9". Empty for ideas from the conversation, which are not sourced. */
  readonly from: readonly UnitSource[];
}

export interface UnitSource {
  readonly material: MaterialId;
  readonly where: string;
}

export interface LibraryEvent {
  readonly type: "library";
  readonly library: Library;
}

export const emptyLibrary: Library = { materials: [], units: [], knowledge: {} };
