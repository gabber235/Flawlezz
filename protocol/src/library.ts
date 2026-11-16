import type { ConversationId, FactId, LessonId, MaterialId, RegionId, TeachingId, UnitId } from "./ids.ts";

/**
 * Everything the learner works with, in one space: the material they added, the map of ideas
 * read from it, where the learner stands on each idea, and the lessons taken. The engine owns
 * it and sends the whole library on every change.
 */
export interface Library {
  readonly materials: readonly Material[];
  /**
   * Every idea found so far, across all material. Disjoint subjects are fine. Those the learner
   * set aside are here too, marked, but off the map: see `onMap`.
   */
  readonly units: readonly Unit[];
  /** The regions ideas sit in, each on an island. Every region holds at least one idea, on the map or set aside. */
  readonly regions: readonly Region[];
  /** What the tutor found out about the learner, per idea. Ideas not yet probed are absent. */
  readonly knowledge: Readonly<Record<UnitId, Knowledge>>;
  /** Every lesson, oldest first. */
  readonly lessons: readonly Lesson[];
  /** Facts about the learner the tutor keeps (an exam date, a goal, how they like to learn). They can see and remove them. */
  readonly facts: readonly Fact[];
  /** Changes the tutor proposed to how it teaches this learner, oldest first. Only adopted ones shape its teaching. */
  readonly teaching: readonly TeachingChange[];
}

export interface Fact {
  readonly id: FactId;
  readonly text: string;
  /** When the tutor noted it, in milliseconds since the epoch. */
  readonly at: number;
}

/**
 * A change the tutor proposed to its own teaching, from what it saw across lessons. It shapes
 * the teaching only once the learner said yes; at most one is proposed at a time.
 */
export interface TeachingChange {
  readonly id: TeachingId;
  /** The rule, addressed to the tutor: "Show a worked example before the general formula." */
  readonly rule: string;
  /** What the tutor saw that led to it, in a sentence the learner reads. */
  readonly why: string;
  /** When the tutor proposed it, in milliseconds since the epoch. */
  readonly at: number;
  readonly status: TeachingStatus;
}

export type TeachingStatus =
  /** Waiting for the learner's answer. */
  | { readonly kind: "proposed" }
  | { readonly kind: "adopted"; readonly at: number }
  | { readonly kind: "declined"; readonly at: number }
  /** Adopted, then taken back by the learner. */
  | { readonly kind: "undone"; readonly at: number }
  /** Never answered: a newer proposal took its place. */
  | { readonly kind: "dropped" };

/**
 * A lesson: its own place with its own conversation, built from the gap the tutor found.
 * Open while it runs; stopped when the learner left halfway (it can be resumed); finished
 * when the tutor closed it, with the ideas that lit up.
 */
export interface Lesson {
  readonly id: LessonId;
  readonly conversation: ConversationId;
  /** What the learner sees: "The sampling distribution of the mean". */
  readonly title: string;
  /** The idea at the edge of what they know, which the lesson teaches. */
  readonly idea: UnitId;
  /** Why this one, now, in a sentence the lesson opens with. */
  readonly why: string;
  /** About how long it takes, in minutes. */
  readonly minutes: number;
  readonly status: LessonStatus;
  /** When it started, in milliseconds since the epoch. */
  readonly startedAt: number;
}

export type LessonStatus =
  | { readonly kind: "open" }
  | { readonly kind: "stopped"; readonly at: number }
  | {
      readonly kind: "finished";
      readonly learned: readonly UnitId[];
      readonly summary: string;
      /** What the tutor noticed about its own teaching in this lesson, when something stood out: evidence for a teaching change. */
      readonly noticed?: string;
    };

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
  /** The region it sits in. */
  readonly region: RegionId;
  /** Ideas this one builds on, on the map or set aside. */
  readonly needs: readonly UnitId[];
  /** Where it was read: the material and the spot, such as "Pages 4 to 9". Empty for ideas from the conversation, which are not sourced. */
  readonly from: readonly UnitSource[];
  /**
   * Set aside by the learner: off the map and out of the tutor's way, with what the tutor noted
   * kept. Reading never brings it back; only the learner asking does.
   */
  readonly aside?: true;
}

/** The ideas on the map: all but those the learner set aside. */
export const onMap = (units: readonly Unit[]): readonly Unit[] => units.filter((unit) => !unit.aside);

/**
 * A part of an island where related ideas sit: "Starlink queue management" on the island
 * "Networking". Islands are whole domains, far apart from each other.
 */
export interface Region {
  readonly id: RegionId;
  readonly name: string;
  /** The island it lies on. Regions with the same island name share that island. */
  readonly island: string;
}

export interface UnitSource {
  readonly material: MaterialId;
  readonly where: string;
}

export interface LibraryEvent {
  readonly type: "library";
  readonly library: Library;
}

export const emptyLibrary: Library = { materials: [], units: [], regions: [], knowledge: {}, lessons: [], facts: [], teaching: [] };
