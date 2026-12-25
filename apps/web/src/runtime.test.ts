import {expect, test} from "bun:test";

test("the Bun running the tests is the Bun the project pins", async () => {
  const manifest: {packageManager: string} = await Bun.file(new URL("../package.json", import.meta.url)).json();
  expect(`bun@${Bun.version}`).toBe(manifest.packageManager);
});
