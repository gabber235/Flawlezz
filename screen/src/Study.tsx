import { useEffect, useRef, useState } from "react";
import { mainConversation, type AiConnection, type LessonId, type SearchSetup } from "@flawlezz/protocol";
import { Chat } from "./chat/Chat.tsx";
import { useLibrary } from "./chat/use-library.ts";
import type { EngineClient } from "./engine/client.ts";
import { LessonPlace } from "./lesson/LessonPlace.tsx";

type Place = { readonly kind: "chat" } | { readonly kind: "lesson"; readonly lesson: LessonId };

interface StudyProps {
  readonly client: EngineClient;
  readonly ai: Extract<AiConnection, { status: "connected" }>;
  readonly search: SearchSetup;
}

/**
 * Where the learner is: the main chat or a lesson, each its own place. A lesson that opens
 * takes them there; stopping it, here or on another screen, brings them back to the chat.
 */
export function Study({ client, ai, search }: StudyProps) {
  const library = useLibrary(client);
  const [place, setPlace] = useState<Place>({ kind: "chat" });
  // Each lesson takes the learner there once when it opens, so going back to the chat sticks.
  const taken = useRef(new Set<LessonId>());

  useEffect(() => {
    const open = library.lessons.find((lesson) => lesson.status.kind === "open");
    if (open && !taken.current.has(open.id)) {
      taken.current.add(open.id);
      setPlace({ kind: "lesson", lesson: open.id });
      return;
    }
    // A stopped lesson leaves; a resumed one may take the learner in again.
    for (const lesson of library.lessons) if (lesson.status.kind === "stopped") taken.current.delete(lesson.id);
    setPlace((current) => (current.kind === "lesson" && library.lessons.find((l) => l.id === current.lesson)?.status.kind === "stopped" ? { kind: "chat" } : current));
  }, [library.lessons]);

  const lesson = place.kind === "lesson" ? library.lessons.find((l) => l.id === place.lesson) : undefined;
  if (lesson) return <LessonPlace key={lesson.id} client={client} lesson={lesson} library={library} onDone={() => setPlace({ kind: "chat" })} />;
  return <Chat client={client} conversationId={mainConversation} ai={ai} search={search} library={library} onOpenLesson={(id) => setPlace({ kind: "lesson", lesson: id })} />;
}
