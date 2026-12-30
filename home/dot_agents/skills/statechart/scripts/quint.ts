import { execFile } from "node:child_process";
import fs from "node:fs";
import net from "node:net";
import path from "node:path";
import { promisify } from "node:util";
import { shortNames } from "./frontends/quint-names.ts";

const freePort = () =>
  new Promise<number>((resolve, reject) => {
    const server = net.createServer();
    server.on("error", reject);
    server.listen(0, "127.0.0.1", () => {
      const address = server.address();
      server.close(() => resolve(typeof address === "object" && address ? address.port : 0));
    });
  });

export type QuintSpec = { file: string; main: string; invariants: string[]; temporal: string[] };

/** Compiles a Quint module to a TLA+ spec and a TLC config in `dir`. */
export async function compileQuint({ file, main, invariants, temporal }: QuintSpec, dir: string) {
  const args = ["compile", path.resolve(file), "--target", "tlaplus", "--main", main];
  if (invariants.length) args.push("--invariant", invariants.join(","));
  if (temporal.length) args.push("--temporal", temporal.join(","));
  args.push("--server-endpoint", `localhost:${await freePort()}`);
  let stdout: string;
  try {
    ({ stdout } = await promisify(execFile)("quint", args, { cwd: dir, maxBuffer: 1 << 28 }));
  } catch (error) {
    const { stderr, message } = error as Error & { stderr?: string };
    throw new Error(`quint could not compile ${file}:\n${stderr?.trim() || message}`);
  }
  const start = stdout.search(/^-+ MODULE /m);
  if (start === -1) throw new Error(`quint compile printed no TLA+ module:\n${stdout.trim()}`);
  const tla = stdout.slice(start);

  const names = shortNames(tla, fs.readFileSync(file, "utf8"), main);
  const specFile = path.join(dir, `${main}.tla`);
  fs.writeFileSync(
    specFile,
    tla.replace(/\w+/g, (word) => names.get(word) ?? word),
  );

  const configFile = path.join(dir, `${main}.cfg`);
  const lines = ["INIT q_init", "NEXT q_step", "CHECK_DEADLOCK FALSE"];
  for (const name of invariants) lines.push(`INVARIANT ${name}`);
  for (const name of temporal) lines.push(`PROPERTY ${name}`);
  fs.writeFileSync(configFile, lines.join("\n"));
  return { specFile, configFile };
}
