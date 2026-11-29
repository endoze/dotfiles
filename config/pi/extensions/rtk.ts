// RTK Pi extension. Rewrites bash commands to use rtk for token savings.
// Requires rtk >= 0.23.0 in PATH.
//
// This is a thin delegating extension. All rewrite logic lives in `rtk rewrite`,
// which is RTK's single source of truth.

import type {
  BashToolCallEvent,
  ExtensionAPI,
  ToolCallEvent,
} from "@earendil-works/pi-coding-agent";

const REWRITE_TIMEOUT_MS = 2_000;
const MIN_SUPPORTED_RTK_MINOR = 23;

function isBashToolCallEvent(event: ToolCallEvent): event is BashToolCallEvent {
  return event.toolName === "bash";
}

function parseSemver(raw: string): [number, number, number] | null {
  const match = raw.trim().match(/(\d+)\.(\d+)\.(\d+)/);
  if (!match) return null;
  return [
    Number.parseInt(match[1], 10),
    Number.parseInt(match[2], 10),
    Number.parseInt(match[3], 10),
  ];
}

async function rewriteCommand(
  pi: ExtensionAPI,
  command: string,
  signal?: AbortSignal,
): Promise<string | null> {
  const result = await pi.exec("rtk", ["rewrite", command], {
    timeout: REWRITE_TIMEOUT_MS,
    signal,
  });

  if (result.killed) return null;
  if (result.code !== 0 && result.code !== 3) return null;
  return result.stdout.trim() || null;
}

type StatusContext = {
  ui?: {
    setStatus?: (key: string, text: string) => void;
  };
};

function registerRtkUnavailableNotice(pi: ExtensionAPI) {
  let reason: string | undefined;
  let sessionContext: StatusContext | undefined;

  const applyStatus = () => {
    if (!reason || !sessionContext) return;
    try {
      sessionContext.ui?.setStatus?.("rtk", `RTK disabled: ${reason}`);
    } catch {
      // Status reporting must not affect the extension's fail-open behavior.
    }
  };

  try {
    pi.on("session_start", (_event: unknown, ctx: unknown) => {
      sessionContext = ctx as StatusContext;
      applyStatus();
    });
  } catch {
    return (_reason: string) => {};
  }

  return (nextReason: string) => {
    reason = nextReason;
    applyStatus();
  };
}

export default async function (pi: ExtensionAPI) {
  const reportRtkUnavailable = registerRtkUnavailableNotice(pi);

  const version = await pi.exec("rtk", ["--version"], {
    timeout: REWRITE_TIMEOUT_MS,
  });

  if (version.code !== 0) {
    reportRtkUnavailable("rtk binary not found in PATH");
    console.warn("[rtk] rtk binary not found in PATH; extension disabled");
    return;
  }

  const parsed = parseSemver(version.stdout.replace(/^rtk\s+/, ""));
  if (parsed) {
    const [major, minor] = parsed;
    if (major === 0 && minor < MIN_SUPPORTED_RTK_MINOR) {
      const reason = `rtk ${parsed.join(".")} is too old (need >= 0.23.0)`;
      reportRtkUnavailable(reason);
      console.warn(`[rtk] ${reason}; extension disabled`);
      return;
    }
  }

  pi.on("tool_call", async (event, ctx) => {
    try {
      if (!isBashToolCallEvent(event)) return;

      const command = event.input.command;
      if (typeof command !== "string" || command.trim() === "") return;
      if (command.startsWith("rtk ")) return;
      if (process.env.RTK_DISABLED === "1") return;

      const rewritten = await rewriteCommand(pi, command, ctx.signal);
      if (rewritten && rewritten !== command) {
        event.input.command = rewritten;
      }
    } catch (error) {
      console.warn(
        "[rtk] unexpected error in tool_call handler; passing through command",
        error,
      );
    }
  });
}
