// Why a provider would not answer, in the few kinds a learner can act on. The app words them;
// the provider's own message stays on the server.

import { APICallError, type LanguageModelV4 } from "@ai-sdk/provider";
import { wrapLanguageModel } from "ai";

export const refusals = ["key", "credit", "model", "busy", "outage"] as const;
export type Refusal = (typeof refusals)[number];

/** What a failed call means. A provider may report a bad key or an empty account as a 400 or 429. */
function refusalOf(error: APICallError): Refusal | null {
	const status = error.statusCode ?? 0;
	const said = `${error.message} ${error.responseBody ?? ""}`;
	if (status === 401 || /API_KEY_INVALID|API key not valid/i.test(said)) {
		return "key";
	}
	if (
		status === 402 ||
		/insufficient_quota|credit balance is too low/i.test(said)
	) {
		return "credit";
	}
	if (status === 403 || status === 404) return "model";
	if (status === 429) return "busy";
	return status >= 500 ? "outage" : null;
}

const mark = "Provider refusal: ";

/**
 * Labels a refused call with its kind. The Agent keeps only an error's message, which names no
 * status, so the kind goes first in it. It still repeats what was worth repeating.
 */
function labelled(error: unknown): unknown {
	if (!APICallError.isInstance(error)) return error;
	const kind = refusalOf(error);
	if (!kind) return error;
	return new APICallError({
		message: `${mark}${kind}. ${error.message}`,
		url: error.url,
		requestBodyValues: error.requestBodyValues,
		cause: error,
		isRetryable: error.isRetryable,
		...(error.statusCode === undefined ? {} : { statusCode: error.statusCode }),
		...(error.responseHeaders
			? { responseHeaders: error.responseHeaders }
			: {}),
		...(error.responseBody === undefined
			? {}
			: { responseBody: error.responseBody }),
	});
}

/** `model`, with the refusals of its provider labelled. */
export const namingRefusals = (model: LanguageModelV4): LanguageModelV4 =>
	wrapLanguageModel({
		model,
		middleware: {
			specificationVersion: "v4",
			wrapStream: async ({ doStream }) => {
				try {
					return await doStream();
				} catch (error) {
					throw labelled(error);
				}
			},
			wrapGenerate: async ({ doGenerate }) => {
				try {
					return await doGenerate();
				} catch (error) {
					throw labelled(error);
				}
			},
		},
	});

/** The kind in the error of a failed reply, or null when it failed for another reason. */
export function refusalIn(error: string | undefined): Refusal | null {
	const at = error?.indexOf(mark) ?? -1;
	if (!error || at < 0) return null;
	const rest = error.slice(at + mark.length);
	return refusals.find((kind) => rest.startsWith(`${kind}.`)) ?? null;
}
