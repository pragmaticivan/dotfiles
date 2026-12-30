import { Buffer } from "node:buffer";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { pathToFileURL } from "node:url";
import { inspect } from "node:util";
import { checkView } from "./frontends/view.ts";
import { compile } from "./pipeline.ts";
import { compileQuint, type QuintSpec } from "./quint.ts";
import { check, messageOf } from "./run.ts";

export type Input =
  | ({ kind: "quint" } & QuintSpec)
  | { kind: "tla"; specFile: string; configFile: string };

const [stage, inputJson, viewFile] = process.argv.slice(2);

try {
  const input: Input = JSON.parse(inputJson);
  const view = checkView(
    viewFile ? await import(pathToFileURL(path.resolve(viewFile)).href) : {},
    inspect,
  );
  const { specFile, configFile } =
    input.kind === "quint"
      ? await compileQuint(input, fs.mkdtempSync(path.join(os.tmpdir(), "quint-")))
      : input;
  const compiled = compile(await check(specFile, configFile), view);
  const draft = path.join(stage, "draft");
  fs.mkdirSync(draft);
  for (const [name, parts] of compiled.files) {
    const fd = fs.openSync(path.join(draft, name), "wx");
    try {
      for (const part of parts)
        fs.writeSync(fd, typeof part === "string" ? Buffer.from(part) : part);
      fs.writeSync(fd, "\n");
    } finally {
      fs.closeSync(fd);
    }
  }
  fs.renameSync(draft, path.join(stage, "done"));
  process.exit(compiled.exit);
} catch (error) {
  console.error(messageOf(error));
  process.exit(2);
}
