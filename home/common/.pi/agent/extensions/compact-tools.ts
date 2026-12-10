import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { Text } from "@earendil-works/pi-tui";

const MAX = 100;

/** One-line summary of a tool call's arguments. */
function summarise(args: any): string {
  if (!args || typeof args !== "object") return "";
  const v = args.command ?? args.path ?? args.pattern ?? args.query ?? args.url ?? Object.values(args)[0];
  const s = (typeof v === "string" ? v : JSON.stringify(v ?? "")).replace(/\s+/g, " ").trim();
  return s.length > MAX ? s.slice(0, MAX - 1) + "…" : s;
}

/** Renders every tool call as a single line; Ctrl+O shows the full built-in view. */
export default function (pi: ExtensionAPI) {
  pi.registerToolRenderer((toolName, next) => {
    const base = next();
    return {
      ...base,
      renderCall(args: any, theme: any, context: any) {
        if (context.expanded && base?.renderCall) return base.renderCall(args, theme, context);
        return new Text(theme.fg("toolTitle", theme.bold(toolName)) + " " + theme.fg("muted", summarise(args)), 0, 0);
      },
      renderResult(result: any, options: any, theme: any, context: any) {
        if (options.expanded) {
          if (base?.renderResult) return base.renderResult(result, options, theme, context);
          const out = (result.content ?? []).filter((c: any) => c.type === "text").map((c: any) => c.text).join("\n");
          return new Text(theme.fg("toolOutput", out), 0, 0);
        }
        if (options.isPartial) return new Text(theme.fg("dim", "…"), 0, 0);
        const secs = context.durationMs != null ? ` ${(context.durationMs / 1000).toFixed(1)}s` : "";
        return new Text(context.isError ? theme.fg("error", "✗ failed" + secs) : theme.fg("success", "✓" + secs), 0, 0);
      },
    };
  });
}
