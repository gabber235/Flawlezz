/* eslint-disable */
/**
 * Generated `api` utility.
 *
 * THIS CODE IS AUTOMATICALLY GENERATED.
 *
 * To regenerate, run `npx convex dev`.
 * @module
 */

import type * as admin from "../admin.js";
import type * as auth from "../auth.js";
import type * as conversations from "../conversations.js";
import type * as crons from "../crons.js";
import type * as documentIndex from "../documentIndex.js";
import type * as documentTools from "../documentTools.js";
import type * as documents from "../documents.js";
import type * as drawings from "../drawings.js";
import type * as email from "../email.js";
import type * as emailCode from "../emailCode.js";
import type * as emailPicture from "../emailPicture.js";
import type * as env from "../env.js";
import type * as hearing from "../hearing.js";
import type * as home from "../home.js";
import type * as http from "../http.js";
import type * as ideas from "../ideas.js";
import type * as keys from "../keys.js";
import type * as lessons from "../lessons.js";
import type * as logs from "../logs.js";
import type * as materials from "../materials.js";
import type * as mcp from "../mcp.js";
import type * as mcpPages from "../mcpPages.js";
import type * as models from "../models.js";
import type * as notes from "../notes.js";
import type * as pageDrawing from "../pageDrawing.js";
import type * as pages from "../pages.js";
import type * as pagesInView from "../pagesInView.js";
import type * as pictures from "../pictures.js";
import type * as profile from "../profile.js";
import type * as prompt from "../prompt.js";
import type * as recall from "../recall.js";
import type * as recordings from "../recordings.js";
import type * as references from "../references.js";
import type * as saying from "../saying.js";
import type * as scenes from "../scenes.js";
import type * as scripted from "../scripted.js";
import type * as seal from "../seal.js";
import type * as shown from "../shown.js";
import type * as sources from "../sources.js";
import type * as tools from "../tools.js";
import type * as trials from "../trials.js";
import type * as tutor from "../tutor.js";
import type * as usage from "../usage.js";
import type * as web from "../web.js";
import type * as words from "../words.js";

import type {
  ApiFromModules,
  FilterApi,
  FunctionReference,
} from "convex/server";

declare const fullApi: ApiFromModules<{
  admin: typeof admin;
  auth: typeof auth;
  conversations: typeof conversations;
  crons: typeof crons;
  documentIndex: typeof documentIndex;
  documentTools: typeof documentTools;
  documents: typeof documents;
  drawings: typeof drawings;
  email: typeof email;
  emailCode: typeof emailCode;
  emailPicture: typeof emailPicture;
  env: typeof env;
  hearing: typeof hearing;
  home: typeof home;
  http: typeof http;
  ideas: typeof ideas;
  keys: typeof keys;
  lessons: typeof lessons;
  logs: typeof logs;
  materials: typeof materials;
  mcp: typeof mcp;
  mcpPages: typeof mcpPages;
  models: typeof models;
  notes: typeof notes;
  pageDrawing: typeof pageDrawing;
  pages: typeof pages;
  pagesInView: typeof pagesInView;
  pictures: typeof pictures;
  profile: typeof profile;
  prompt: typeof prompt;
  recall: typeof recall;
  recordings: typeof recordings;
  references: typeof references;
  saying: typeof saying;
  scenes: typeof scenes;
  scripted: typeof scripted;
  seal: typeof seal;
  shown: typeof shown;
  sources: typeof sources;
  tools: typeof tools;
  trials: typeof trials;
  tutor: typeof tutor;
  usage: typeof usage;
  web: typeof web;
  words: typeof words;
}>;

/**
 * A utility for referencing Convex functions in your app's public API.
 *
 * Usage:
 * ```js
 * const myFunctionReference = api.myModule.myFunction;
 * ```
 */
export declare const api: FilterApi<
  typeof fullApi,
  FunctionReference<any, "public">
>;

/**
 * A utility for referencing Convex functions in your app's internal API.
 *
 * Usage:
 * ```js
 * const myFunctionReference = internal.myModule.myFunction;
 * ```
 */
export declare const internal: FilterApi<
  typeof fullApi,
  FunctionReference<any, "internal">
>;

export declare const components: {
  betterAuth: import("../betterAuth/_generated/component.js").ComponentApi<"betterAuth">;
  agent: import("@convex-dev/agent/_generated/component.js").ComponentApi<"agent">;
};
