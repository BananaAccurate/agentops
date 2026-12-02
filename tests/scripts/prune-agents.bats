#!/usr/bin/env bats
# prune-agents.sh: the summary must count what it lists or deletes, and
# protected knowledge directories must survive an --execute run.

setup() {
  source "$(git rev-parse --show-toplevel)/lib/bats-common.bash"
  SCRIPT="$(bats_repo_root)/scripts/prune-agents.sh"
  TMP="$(mktemp -d)"
  bats_init_repo "$TMP"
  mkdir -p .agents/handoff .agents/ao/subagent-outputs .agents/knowledge/pending .agents/learnings
  for i in $(seq 1 25); do echo "h$i" > ".agents/handoff/h$i.md"; done
  for i in $(seq 1 55); do echo "s$i" > ".agents/ao/subagent-outputs/s$i.md"; done
  for i in $(seq 1 3); do
    echo "p$i" > ".agents/knowledge/pending/old$i.md"
    touch -d '30 days ago' ".agents/knowledge/pending/old$i.md"
  done
  echo fresh > .agents/knowledge/pending/fresh.md
  echo keep > .agents/learnings/keep.md
}

teardown() { rm -rf "$TMP"; }

@test "dry run summary counts every file it would delete" {
  # handoff keeps 10 of 25 (15), subagent-outputs keeps 50 of 55 (5), 3 old pending
  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Files that would be deleted: 23"* ]]
  [ "$(find .agents -type f | wc -l | tr -d ' ')" -eq 85 ]
}

@test "quiet dry run reports the same count" {
  run bash "$SCRIPT" --quiet
  [ "$status" -eq 0 ]
  [[ "$output" == *"Files that would be deleted: 23"* ]]
}

@test "execute deletes exactly the listed files and spares protected dirs" {
  run bash "$SCRIPT" --execute --quiet
  [ "$status" -eq 0 ]
  [[ "$output" == *"Files deleted: 23"* ]]
  [ "$(find .agents/handoff -type f | wc -l | tr -d ' ')" -eq 10 ]
  [ "$(find .agents/ao/subagent-outputs -type f | wc -l | tr -d ' ')" -eq 50 ]
  [ -f .agents/knowledge/pending/fresh.md ]
  [ ! -f .agents/knowledge/pending/old1.md ]
  [ -f .agents/learnings/keep.md ]
}

@test "file names with spaces are deleted, not skipped" {
  for i in $(seq 1 12); do echo x > ".agents/handoff/with space $i.md"; done
  run bash "$SCRIPT" --execute --quiet
  [ "$status" -eq 0 ]
  [ "$(find .agents/handoff -type f | wc -l | tr -d ' ')" -eq 10 ]
}
