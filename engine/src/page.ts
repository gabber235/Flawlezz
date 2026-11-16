/** A page the tutor read from an open source: Wikipedia, arXiv or the web. */
export interface Page {
	readonly url: string;
	readonly site: string;
	readonly title: string;
	readonly text: string;
}

/** Why a search or a read failed, in words the tutor can read and pass on. */
export class SourceProblem extends Error {}
