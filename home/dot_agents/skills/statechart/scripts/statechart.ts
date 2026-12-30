#!/usr/bin/env node
import { type ChildProcess, spawn } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { parseArgs } from "node:util";
import { killGroup } from "./kill.ts";
import { messageOf } from "./run.ts";
import type { Input } from "./worker.ts";

const USAGE = `Usage: statechart MODEL.qnt [--main MODULE] [--invariant A,B] [--temporal C] [--view FILE] [--out DIR]
       statechart SPEC.tla [--config FILE] [--view FILE] [--out DIR]

Checks a Quint model or a TLA+ spec with TLC and draws its state graph as Mermaid.
  --main MODULE    The Quint module to check. Default: the name of MODEL.qnt.
  --invariant A,B  Quint invariants to check. Each one gets its own result.
  --temporal C     Quint temporal properties to check.
  --config FILE    TLC config (TLA+ only). Default: SPEC.cfg beside the spec.
  --view FILE      A module that gives plain-English labels, a title, and groups.
                   Exports: state(vars), step(action, from, to), group(vars), colors, title.
                   state() returns a string for a flat chart, an array for parent states, or an
                   object for regions. colors gives each group blue, orange, purple, yellow,
                   teal, tan, or pink.
  --out DIR        Output folder (must be new or empty). Default: MODULE-chart or SPEC-chart
                   beside the input.
Exit code: 0 when every rule holds, 1 when a rule breaks, 2 on a tool or check error, 130 or 143
on SIGINT or SIGTERM. Only exits 0 and 1 write output.`;

let stop: NodeJS.Signals | undefined;
const stopped = new Promise<void>((resolve) => {
  for (const name of ["SIGINT", "SIGTERM"] as const)
    process.on(name, () => {
      stop ??= name;
      resolve();
    });
});

let input: Input;
let viewFile: string | undefined;
let out: string;
try {
  const { values: flags, positionals } = parseArgs({
    allowPositionals: true,
    options: {
      main: { type: "string" },
      invariant: { type: "string" },
      temporal: { type: "string" },
      config: { type: "string" },
      view: { type: "string" },
      out: { type: "string" },
    },
  });
  if (positionals.length !== 1) throw new Error("Give one MODEL.qnt or SPEC.tla.");
  const [file] = positionals;
  const beside = (name: string) => path.join(path.dirname(file), name);
  if (file.endsWith(".qnt")) {
    if (flags.config !== undefined) throw new Error("--config applies only to TLA+ specs.");
    const main = flags.main ?? path.basename(file, ".qnt");
    const names = (flag = "") => flag.split(",").filter(Boolean);
    input = {
      kind: "quint",
      file,
      main,
      invariants: names(flags.invariant),
      temporal: names(flags.temporal),
    };
    out = flags.out ?? beside(`${main}-chart`);
  } else {
    if (flags.main ?? flags.invariant ?? flags.temporal)
      throw new Error("--main, --invariant, and --temporal apply only to Quint models.");
    const name = path.basename(file, ".tla");
    input = { kind: "tla", specFile: file, configFile: flags.config ?? beside(`${name}.cfg`) };
    out = flags.out ?? beside(`${name}-chart`);
  }
  viewFile = flags.view;
} catch (error) {
  console.error(`${messageOf(error)}\n\n${USAGE}`);
  process.exit(2);
}

const codeOf = (error: unknown) =>
  error instanceof Error && "code" in error ? error.code : undefined;

try {
  if (input.kind === "quint" && !fs.existsSync(input.file))
    throw new Error(`Cannot find the Quint model ${input.file}.`);
  if (input.kind === "tla" && !fs.existsSync(input.configFile))
    throw new Error(`Cannot find the TLC config ${input.configFile}. Pass --config FILE.`);

  let entries: string[] = [];
  let dest: string;
  try {
    entries = fs.readdirSync(out);
    dest = fs.realpathSync(out);
  } catch (error) {
    if (codeOf(error) !== "ENOENT")
      throw new Error(
        `${out} cannot be the output folder. ${messageOf(error)}. Pass --out with a new folder.`,
        { cause: error },
      );
    if (fs.lstatSync(out, { throwIfNoEntry: false }))
      throw new Error(
        `${out} cannot be the output folder. It is a broken link. Pass --out with a new folder.`,
        { cause: error },
      );
    dest = path.resolve(out);
  }
  if (entries.length)
    throw new Error(
      `${out} is not empty. It has ${entries.sort()[0]}. The command writes only to a new or empty folder. Pass --out with a new folder.`,
    );

  let base = path.dirname(dest);
  while (!fs.existsSync(base)) base = path.dirname(base);
  const stage = fs.mkdtempSync(path.join(base, `.${path.basename(dest)}.statechart-`));
  const done = path.join(stage, "done");
  let tmp: string | undefined;
  let janitor: ChildProcess | undefined;
  let exitCode: number;
  try {
    tmp = fs.mkdtempSync(path.join(os.tmpdir(), "statechart-"));
    const runtime = process.versions.deno
      ? [
          "run",
          "--quiet",
          "--no-prompt",
          "--allow-read",
          "--allow-write",
          "--allow-run",
          "--allow-env",
        ]
      : process.execArgv;
    const workerArgs = [stage, JSON.stringify(input), ...(viewFile ? [viewFile] : [])];
    const worker = spawn(
      process.execPath,
      [...runtime, path.join(import.meta.dirname, "worker.ts"), ...workerArgs],
      {
        detached: true,
        stdio: ["ignore", "inherit", "inherit"],
        env: { ...process.env, TMPDIR: tmp, TEMP: tmp, TMP: tmp },
      },
    );
    janitor = spawn(
      process.execPath,
      [...runtime, path.join(import.meta.dirname, "janitor.ts"), String(worker.pid), stage, tmp],
      { detached: true, stdio: ["pipe", "ignore", "ignore"] },
    );
    const toJanitor = janitor.stdin;
    toJanitor?.on("error", () => {});
    const exited = new Promise<number>((resolve) =>
      worker.on("exit", (code) => {
        toJanitor?.write("exited\n");
        resolve(code ?? 2);
      }),
    );
    await Promise.race([stopped, exited]);
    const running = worker.exitCode === null && worker.signalCode === null;
    const groupOutlivesWorker = process.platform !== "win32";
    if (worker.pid !== undefined && (running || groupOutlivesWorker)) await killGroup(worker.pid);
    const verdict = await exited;
    if (stop) {
      console.error(`${stop} stopped the check, so the command wrote nothing.`);
      exitCode = 128 + os.constants.signals[stop];
    } else if (worker.signalCode) {
      console.error(`${worker.signalCode} killed the check, so the command wrote nothing.`);
      exitCode = 2;
    } else if ((verdict === 0 || verdict === 1) && fs.existsSync(done)) {
      fs.mkdirSync(path.dirname(dest), { recursive: true });
      try {
        fs.renameSync(done, dest);
      } catch (error) {
        if (codeOf(error) !== "ENOTEMPTY" && codeOf(error) !== "EEXIST") throw error;
        throw new Error(
          `${path.join(out, fs.readdirSync(dest).sort()[0])} appeared while the check ran, so the command wrote nothing. Pass --out with a new folder.`,
          { cause: error },
        );
      }
      process.stdout.write(fs.readFileSync(path.join(dest, "report.md")));
      console.log(`\nWrote ${out}`);
      exitCode = verdict;
    } else exitCode = 2;
  } finally {
    fs.rmSync(stage, { recursive: true, force: true });
    if (tmp) fs.rmSync(tmp, { recursive: true, force: true });
    janitor?.kill("SIGKILL");
  }
  process.exit(exitCode);
} catch (error) {
  console.error(messageOf(error));
  process.exit(2);
}
