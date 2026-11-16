import "@fontsource-variable/lexend";
import "@fontsource/fredoka/500.css";
import "@fontsource/fredoka/600.css";
import "./theme.css";
import "./controls.css";
import "./startup.css";
import { StrictMode } from "react";
import { createRoot } from "react-dom/client";
import { App } from "./App.tsx";
import { listenForPresses } from "./juice/juice.ts";
import { startTextSize } from "./text-size/text-size.ts";

listenForPresses(document);
startTextSize(window);

createRoot(document.getElementById("root")!).render(
  <StrictMode>
    <App />
  </StrictMode>,
);
