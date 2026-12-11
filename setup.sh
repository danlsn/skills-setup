#!/bin/sh
# Run ./setup.sh with Node.js 22.20+ and npm to install the locked public skills.
# This performs a user-level install and can replace skills with the same name.
set -eu

repo_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
export DISABLE_TELEMETRY=1

node --input-type=module - "$repo_dir/skills-lock.json" <<'JS'
import { spawnSync } from 'node:child_process';
import { readFileSync } from 'node:fs';

const lock = JSON.parse(readFileSync(process.argv[2], 'utf8'));
if (lock.version !== 2 || !lock.skills || !Object.keys(lock.skills).length) {
  throw new Error('Expected a nonempty Vercel Skills v2 lockfile');
}

const groups = new Map();
for (const [name, entry] of Object.entries(lock.skills)) {
  const { source, sourceType, commit } = entry;
  if (sourceType !== 'github' || !/^[\w.-]+\/[\w.-]+$/.test(source)
      || !/^[0-9a-f]{40}$/.test(commit) || !/^[a-z0-9][a-z0-9-]*$/.test(name)) {
    throw new Error(`Expected a GitHub source pinned to a commit for ${name}`);
  }
  const revision = `https://github.com/${source}.git#${commit}`;
  if (!groups.has(revision)) groups.set(revision, []);
  groups.get(revision).push(name);
}

for (const [revision, names] of groups) {
  const result = spawnSync('npx', [
    '--yes', 'skills@1.10.1', 'add', revision,
    '--global', '--agent', 'codex', 'claude-code',
    '--skill', ...names, '--yes',
  ], { stdio: 'inherit' });
  if (result.error) throw result.error;
  if (result.status !== 0) process.exit(result.status ?? 1);
}
JS
