import { act } from "react";
import { createRoot, type Root } from "react-dom/client";

const globalsUsed = [
	"window",
	"document",
	"HTMLIFrameElement",
	"IS_REACT_ACT_ENVIRONMENT",
] as const;
const mounted = new Set<Root>();
let saved: Map<string, PropertyDescriptor | undefined> | undefined;

function installGlobals() {
	if (saved) {
		return;
	}
	saved = new Map(
		globalsUsed.map((name) => [
			name,
			Object.getOwnPropertyDescriptor(globalThis, name),
		]),
	);
	Object.assign(globalThis, {
		window: globalThis,
		document: { activeElement: null },
		// biome-ignore lint/style/useNamingConvention: the DOM global React checks for, named by the DOM.
		HTMLIFrameElement: class {},
		// biome-ignore lint/style/useNamingConvention: the flag React reads, named by React.
		IS_REACT_ACT_ENVIRONMENT: true,
	});
}

const fakeContainer = () => {
	const ignore = () => undefined;
	const listeners = { addEventListener: ignore, removeEventListener: ignore };
	return {
		...listeners,
		nodeType: 1,
		nodeName: "DIV",
		tagName: "DIV",
		// biome-ignore lint/style/useNamingConvention: the DOM property React reads, named by the DOM.
		namespaceURI: "http://www.w3.org/1999/xhtml",
		ownerDocument: { ...listeners, nodeType: 9, defaultView: globalThis },
	} as unknown as HTMLElement;
};

export interface RenderedHook<T, P> {
	/** What the hook returned on its latest render. */
	readonly result: () => T;
	/** Renders again with new props. */
	readonly rerender: (props: P) => Promise<void>;
	readonly unmount: () => Promise<void>;
}

/**
 * Runs a hook in a real React root, effects and all, without a DOM library. The hook's component
 * renders nothing, so React only needs the few globals it reads while committing; they are put
 * in place for each hook and taken away again by `cleanup`, so other test files never see them.
 */
export async function renderHook<T, P = undefined>(
	use: (props: P) => T,
	initial?: P,
): Promise<RenderedHook<T, P>> {
	installGlobals();
	let latest: { value: T } | undefined;
	function Probe({ props }: { props: P }) {
		latest = { value: use(props) };
		return null;
	}
	const root = createRoot(fakeContainer());
	mounted.add(root);
	await act(() => root.render(<Probe props={initial as P} />));
	return {
		result: () => {
			if (!latest) {
				throw new Error("the hook never rendered");
			}
			return latest.value;
		},
		rerender: async (props) => {
			await act(() => root.render(<Probe props={props} />));
		},
		unmount: async () => {
			if (mounted.delete(root)) {
				await act(() => root.unmount());
			}
		},
	};
}

/** Lets pending promise chains, and the state updates they cause, settle. */
export const settle = () =>
	act(async () => {
		for (let tick = 0; tick < 20; tick++) {
			// biome-ignore lint/performance/noAwaitInLoops: each await lets one more step of a chain run
			await Promise.resolve();
		}
	});

/** Unmounts every hook still mounted and takes the globals away again; call it after each test. */
export async function cleanup(): Promise<void> {
	await act(() => {
		for (const root of mounted) {
			root.unmount();
		}
	});
	mounted.clear();
	for (const [name, descriptor] of saved ?? []) {
		if (descriptor) {
			Object.defineProperty(globalThis, name, descriptor);
		} else {
			delete (globalThis as Record<string, unknown>)[name];
		}
	}
	saved = undefined;
}
