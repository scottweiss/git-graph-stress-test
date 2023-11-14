#!/usr/bin/env bash
set -euo pipefail

# Git Graph Stress Test Generator
# Generates a repo with nightmare branching/merging scenarios for GUI testing.
# Usage: ./generate.sh
# This script reinitializes the repo — safe to re-run.

REPO_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$REPO_DIR"

# Incrementing timestamp for deterministic ordering
TS=1700000000
next_ts() {
  TS=$((TS + 60))
  export GIT_AUTHOR_DATE="@$TS +0000"
  export GIT_COMMITTER_DATE="@$TS +0000"
}

commit() {
  local msg="$1"
  shift
  next_ts
  git add -A
  git commit -m "$msg" "$@"
}

commit_empty() {
  local msg="$1"
  next_ts
  git commit --allow-empty -m "$msg"
}

# ============================================================
# INIT
# ============================================================
# Clean everything except generate.sh itself
rm -rf .git
find . -maxdepth 1 ! -name '.' ! -name 'generate.sh' -exec rm -rf {} +
git init -b main

# Initial commit
echo "# Git Graph Stress Test" > README.md
echo "" >> README.md
echo "Run ./generate.sh to regenerate this repo." >> README.md
commit "Initial commit"

# Create a base file that many branches will modify
mkdir -p src
cat > src/app.js <<'EOF'
// Application entry point
function main() {
  console.log("Hello World");
  init();
  run();
  cleanup();
}

function init() {
  console.log("Initializing...");
}

function run() {
  console.log("Running...");
}

function cleanup() {
  console.log("Cleaning up...");
}

main();
EOF

cat > src/utils.js <<'EOF'
// Utility functions
function add(a, b) { return a + b; }
function subtract(a, b) { return a - b; }
function multiply(a, b) { return a * b; }
function divide(a, b) { return a / b; }
module.exports = { add, subtract, multiply, divide };
EOF

cat > src/config.json <<'EOF'
{
  "name": "stress-test",
  "version": "1.0.0",
  "debug": false,
  "maxRetries": 3,
  "timeout": 5000
}
EOF

commit "Add base application files"

# ============================================================
# SCENARIO 1: Octopus Merge (4+ branches merged at once)
# ============================================================
echo ">>> Scenario 1: Octopus Merge"

OCTOPUS_BASE=$(git rev-parse HEAD)

for i in 1 2 3 4 5; do
  git checkout -b "octopus/tentacle-$i" "$OCTOPUS_BASE"
  echo "// Tentacle $i feature" > "src/tentacle-$i.js"
  commit "Add tentacle $i feature"
done

git checkout main
git merge --no-edit octopus/tentacle-1 octopus/tentacle-2 octopus/tentacle-3 octopus/tentacle-4 octopus/tentacle-5
next_ts
git commit --amend --no-edit --date="@$TS +0000"

# ============================================================
# SCENARIO 2: Criss-Cross Merges
# ============================================================
echo ">>> Scenario 2: Criss-Cross Merges"

git checkout -b criss/alpha
echo "alpha v1" > src/criss-alpha.txt
commit "criss alpha: v1"

git checkout -b criss/beta main
echo "beta v1" > src/criss-beta.txt
commit "criss beta: v1"

# Alpha merges beta
git checkout criss/alpha
git merge --no-edit criss/beta

# Beta does independent work
git checkout criss/beta
echo "beta v2" >> src/criss-beta.txt
commit "criss beta: v2"

# Beta merges alpha (criss-cross!)
git merge --no-edit criss/alpha

# Alpha does more work
git checkout criss/alpha
echo "alpha v2" >> src/criss-alpha.txt
commit "criss alpha: v2"

# Alpha merges beta again
git merge --no-edit criss/beta

# One more round
git checkout criss/beta
echo "beta v3" >> src/criss-beta.txt
commit "criss beta: v3"
git merge --no-edit criss/alpha

git checkout criss/alpha
git merge --no-edit criss/beta

# Merge result back to main
git checkout main
git merge --no-edit criss/alpha

# ============================================================
# SCENARIO 3: Spaghetti Branches
# ============================================================
echo ">>> Scenario 3: Spaghetti Branches"

SPAGHETTI_BASE=$(git rev-parse HEAD)

for i in $(seq 1 8); do
  git checkout -b "spaghetti/strand-$i" "$SPAGHETTI_BASE"
  for j in $(seq 1 3); do
    echo "strand $i, commit $j" >> "src/strand-$i.txt"
    commit "spaghetti strand $i: work $j"
  done
done

# Merge them back in interleaved order to create crossing lines
git checkout main
for i in 3 1 5 2 7 4 8 6; do
  git merge --no-edit "spaghetti/strand-$i"
done

# ============================================================
# SCENARIO 4: Diamond / Reconvergent Merges
# ============================================================
echo ">>> Scenario 4: Diamond Merges"

git checkout -b diamond/root
echo "diamond root" > src/diamond.txt
commit "diamond: root"

# First split
git checkout -b diamond/left
echo "left path" >> src/diamond.txt
commit "diamond: left"

git checkout -b diamond/right diamond/root
echo "right path" > src/diamond-right.txt
commit "diamond: right"

# Second split from left
git checkout -b diamond/left-left diamond/left
echo "left-left" > src/diamond-ll.txt
commit "diamond: left-left"

git checkout -b diamond/left-right diamond/left
echo "left-right" > src/diamond-lr.txt
commit "diamond: left-right"

# Second split from right
git checkout -b diamond/right-left diamond/right
echo "right-left" > src/diamond-rl.txt
commit "diamond: right-left"

git checkout -b diamond/right-right diamond/right
echo "right-right" > src/diamond-rr.txt
commit "diamond: right-right"

# Merge inner pairs
git checkout diamond/left
git merge --no-edit diamond/left-left diamond/left-right

git checkout diamond/right
git merge --no-edit diamond/right-left diamond/right-right

# Merge back together
git checkout diamond/root
git merge --no-edit diamond/left diamond/right

git checkout main
git merge --no-edit diamond/root

# ============================================================
# SCENARIO 5: Long-Lived Parallel Branches (Gitflow nightmare)
# ============================================================
echo ">>> Scenario 5: Gitflow Nightmare"

git checkout -b develop
git checkout -b release/1.0

# Simulate parallel work with cross-merges
for round in 1 2 3 4; do
  git checkout develop
  echo "develop round $round" >> src/develop-log.txt
  commit "develop: sprint $round work"

  git checkout release/1.0
  echo "release hotfix $round" >> src/release-log.txt
  commit "release/1.0: hotfix $round"

  # Merge hotfix back to develop
  git checkout develop
  git merge --no-edit release/1.0

  git checkout main
  echo "main patch $round" >> src/main-log.txt
  commit "main: production patch $round"

  # Periodic merge main into develop
  git checkout develop
  git merge --no-edit main
done

# Release merges
git checkout main
git merge --no-edit release/1.0

git checkout -b release/2.0 develop
echo "release 2.0 prep" > src/release2.txt
commit "release/2.0: preparation"

git checkout main
git merge --no-edit release/2.0

git checkout develop
git merge --no-edit main

# ============================================================
# SCENARIO 6: Branch-from-Branch-from-Branch (Deep Nesting)
# ============================================================
echo ">>> Scenario 6: Deep Nesting"

git checkout main
git checkout -b nest-1
echo "auth module" > src/auth.js
commit "nest-1: base auth"

git checkout -b nest-1-2
echo "oauth provider" > src/oauth.js
commit "nest-1-2: oauth"

git checkout -b nest-1-2-3
echo "google oauth" > src/google-oauth.js
commit "nest-1-2-3: google"

git checkout -b nest-1-2-3-4
echo "refresh token handling" > src/refresh.js
commit "nest-1-2-3-4: refresh tokens"

git checkout -b nest-1-2-3-4-5
echo "retry on failure" > src/retry.js
commit "nest-1-2-3-4-5: retry logic"

# Merge chain going back up (each level merges its child)
git checkout nest-1-2-3-4
git merge --no-edit nest-1-2-3-4-5

git checkout nest-1-2-3
git merge --no-edit nest-1-2-3-4

git checkout nest-1-2
git merge --no-edit nest-1-2-3

git checkout nest-1
git merge --no-edit nest-1-2

git checkout main
git merge --no-edit nest-1

# ============================================================
# SCENARIO 7: Many Branches from Same Commit (Starburst)
# ============================================================
echo ">>> Scenario 7: Starburst"

STAR_BASE=$(git rev-parse HEAD)

for i in $(seq 1 12); do
  git checkout -b "starburst/ray-$i" "$STAR_BASE"
  echo "ray $i" > "src/ray-$i.txt"
  commit "starburst ray $i"
done

# Leave these unmerged — they fan out from one point
git checkout main

# ============================================================
# SCENARIO 8: Orphan Branches
# ============================================================
echo ">>> Scenario 8: Orphan Branches"

git checkout --orphan gh-pages
git rm -rf .
echo "<html><body>Docs</body></html>" > index.html
commit "gh-pages: initial"
echo "<html><body>Docs v2</body></html>" > index.html
commit "gh-pages: update"

git checkout --orphan experiment/totally-separate
git rm -rf .
echo "this is a completely separate history" > EXPERIMENT.md
commit "experiment: separate universe"
echo "more separate work" >> EXPERIMENT.md
commit "experiment: continued"

git checkout --orphan abandoned/prototype
git rm -rf .
echo "prototype code" > proto.js
commit "abandoned prototype v1"
echo "prototype v2" >> proto.js
commit "abandoned prototype v2"
echo "prototype v3" >> proto.js
commit "abandoned prototype v3"

git checkout main

# ============================================================
# SCENARIO 9: Cherry-Picks & Reverts
# ============================================================
echo ">>> Scenario 9: Cherry-Picks & Reverts"

git checkout -b cherry-pick-source
echo "important fix" > src/important-fix.js
commit "important: critical bugfix"
CHERRY_SHA=$(git rev-parse HEAD)

echo "another fix" > src/another-fix.js
commit "important: another fix"
CHERRY_SHA2=$(git rev-parse HEAD)

git checkout main
git cherry-pick "$CHERRY_SHA"
git cherry-pick "$CHERRY_SHA2"

# Revert chain
echo "feature to revert" > src/bad-feature.js
commit "Add bad feature"
REVERT_TARGET=$(git rev-parse HEAD)

next_ts
git revert --no-edit "$REVERT_TARGET"
REVERT_SHA=$(git rev-parse HEAD)

next_ts
git revert --no-edit "$REVERT_SHA"  # revert the revert

# ============================================================
# SCENARIO 10: Conflict Branches (left diverged)
# ============================================================
echo ">>> Scenario 10: Conflict Branches"

CONFLICT_BASE=$(git rev-parse HEAD)

git checkout -b conflict/team-alice "$CONFLICT_BASE"
cat > src/app.js <<'EOF'
// Application entry point - Alice's version
function main() {
  console.log("Hello from Alice");
  initAlice();
  runAlice();
  cleanupAlice();
}

function initAlice() {
  console.log("Alice initializing...");
}

function runAlice() {
  console.log("Alice running...");
}

function cleanupAlice() {
  console.log("Alice cleaning up...");
}

main();
EOF
commit "Alice: rewrite app.js"

echo "alice extra work" > src/alice-extra.js
commit "Alice: extra feature"

git checkout -b conflict/team-bob "$CONFLICT_BASE"
cat > src/app.js <<'EOF'
// Application entry point - Bob's version
function main() {
  console.log("Hello from Bob");
  initBob();
  runBob();
  cleanupBob();
}

function initBob() {
  console.log("Bob initializing...");
}

function runBob() {
  console.log("Bob running...");
}

function cleanupBob() {
  console.log("Bob cleaning up...");
}

main();
EOF
commit "Bob: rewrite app.js"

echo "bob extra work" > src/bob-extra.js
commit "Bob: extra feature"

# Also a 3-way conflict
git checkout -b conflict/team-charlie "$CONFLICT_BASE"
cat > src/utils.js <<'EOF'
// Charlie's utilities
function add(a, b) { return Number(a) + Number(b); }
function subtract(a, b) { return Number(a) - Number(b); }
function multiply(a, b) { return Number(a) * Number(b); }
function divide(a, b) {
  if (b === 0) throw new Error("Division by zero");
  return Number(a) / Number(b);
}
module.exports = { add, subtract, multiply, divide };
EOF
commit "Charlie: rewrite utils.js with validation"

# Leave these unmerged — they conflict with each other

git checkout main

# ============================================================
# SCENARIO 11: Unusual Branch Names
# ============================================================
echo ">>> Scenario 11: Unusual Branch Names"

UNUSUAL_BASE=$(git rev-parse HEAD)

weird_names=(
  "fix/JIRA-1234_urgent-hotfix"
  "feature/this-is-an-extremely-long-branch-name-that-goes-on-and-on-and-probably-breaks-ui-layouts"
  "user/john.doe/experiment"
  "refs-like/heads/trick"
  "release/v2.0.0-rc.1+build.123"
  "hotfix/2024-01-15"
  "dependabot/npm_and_yarn/lodash-4.17.21"
  "UPPERCASE-BRANCH"
  "MiXeD-CaSe-BrAnCh"
  "branch--with---multiple----dashes"
  "branch.with.dots"
)

for name in "${weird_names[@]}"; do
  git checkout -b "$name" "$UNUSUAL_BASE"
  echo "content for $name" > "src/unusual-$(echo "$name" | tr '/' '-' | tr ' ' '-').txt"
  commit "Work on $name"
done

git checkout main

# ============================================================
# SCENARIO 12: Tags Galore
# ============================================================
echo ">>> Scenario 12: Tags"

# Tag current main
git tag v1.0.0
git tag -a v1.0.0-annotated -m "Release v1.0.0"
git tag latest
git tag -a release-candidate-1 -m "First RC"

# Tag on same commit (stacked tags)
git tag also-this-commit
git tag and-this-too
git tag -a verbose-tag-with-a-very-long-name-that-might-overflow -m "Testing long tag names in the UI"

# Tags on various historical commits
i=0
while IFS= read -r sha; do
  git tag "historical-tag-$i" "$sha" 2>/dev/null || true
  i=$((i + 1))
done < <(git log --all --oneline -20 | awk '{print $1}')

# Tag on a merge commit
i=0
while IFS= read -r sha; do
  git tag -a "merge-tag-$i" "$sha" -m "Tag on merge commit $i" 2>/dev/null || true
  i=$((i + 1))
done < <(git log --all --merges --oneline -5 | awk '{print $1}')

# ============================================================
# SCENARIO 13: Empty Commits & Merge of Merges
# ============================================================
echo ">>> Scenario 13: Empty Commits & Merge of Merges"

commit_empty "Empty commit 1: placeholder"
commit_empty "Empty commit 2: another placeholder"
commit_empty "Empty commit 3: yet another"

# Merge of merges: create branches that are themselves merge results, then merge those
git checkout -b merge-of-merge/a
echo "mom-a" > src/mom-a.txt
commit "merge-of-merge: branch A work"

git checkout -b merge-of-merge/b main
echo "mom-b" > src/mom-b.txt
commit "merge-of-merge: branch B work"

git checkout -b merge-of-merge/ab
git merge --no-edit merge-of-merge/a merge-of-merge/b

git checkout -b merge-of-merge/c main
echo "mom-c" > src/mom-c.txt
commit "merge-of-merge: branch C work"

git checkout -b merge-of-merge/d main
echo "mom-d" > src/mom-d.txt
commit "merge-of-merge: branch D work"

git checkout -b merge-of-merge/cd
git merge --no-edit merge-of-merge/c merge-of-merge/d

# Now merge the two merge branches
git checkout main
git merge --no-edit merge-of-merge/ab merge-of-merge/cd

# ============================================================
# SCENARIO 14: Very Long Branch (50+ commits)
# ============================================================
echo ">>> Scenario 14: Long Branch"

git checkout -b feature/marathon
for i in $(seq 1 60); do
  echo "marathon step $i: $(date -r $TS 2>/dev/null || date -d @$TS 2>/dev/null || echo $TS)" >> src/marathon.txt
  commit "marathon: step $i of 60"
done

# Don't merge — leave it diverged from main
git checkout main

# ============================================================
# BONUS: A few more edge cases
# ============================================================
echo ">>> Bonus scenarios"

# Branch that's ahead AND behind main
git checkout -b ahead-and-behind HEAD~5
echo "diverged work 1" > src/diverged1.txt
commit "ahead-and-behind: diverged work 1"
echo "diverged work 2" > src/diverged2.txt
commit "ahead-and-behind: diverged work 2"
echo "diverged work 3" > src/diverged3.txt
commit "ahead-and-behind: diverged work 3"

git checkout main

# Fast-forward-able branch (no divergence, just ahead)
git checkout -b can-fast-forward
echo "ff work" > src/ff.txt
commit "fast-forward: ready to ff merge"

git checkout main

# Branch with a single commit
git checkout -b tiny-branch
echo "tiny" > src/tiny.txt
commit "tiny: one commit wonder"

git checkout main

echo ""
echo "============================================"
echo "  Git Graph Stress Test generated!"
echo "============================================"
echo ""
echo "Stats:"
git log --all --oneline | wc -l | xargs echo "  Total commits:"
git branch | wc -l | xargs echo "  Total branches:"
git tag | wc -l | xargs echo "  Total tags:"
echo ""
echo "  Orphan branches: gh-pages, experiment/totally-separate, abandoned/prototype"
echo "  Conflict branches: conflict/team-alice, conflict/team-bob, conflict/team-charlie"
echo "  Unmerged starburst: starburst/ray-{1..12}"
echo ""
echo "Try: git log --all --oneline --graph"
