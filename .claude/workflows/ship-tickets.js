export const meta = {
  name: 'ship-tickets',
  description:
    'Take the tickets of a spec from GitHub Issue to a reviewed, simulator-verified PR, merged into main once green, until none is left; then check the spec on main and close it out',
  whenToUse:
    'Started by /ship-spec with args {spec: <tracking issue number>, merge?: false}',
  phases: [
    {
      title: 'Frontier',
      detail: 'unblocked ready-for-agent sub-issues of the spec',
      model: 'haiku',
    },
    { title: 'Implement', detail: 'test-first in its own worktree per ticket' },
    {
      title: 'Review',
      detail: 'standards, spec and security; fix; 2 rounds, plus 1 for violations left open',
    },
    {
      title: 'Verify',
      detail: 'acceptance criteria as UI tests in the simulator, with screenshots',
    },
    {
      title: 'Hand-off',
      detail: 'push, screenshots, PR; draft + needs-human when stuck',
      model: 'sonnet',
    },
    {
      title: 'Land',
      detail:
        'wait for CI, resolve conflicts, merge into main through the merge gate, one PR at a time',
    },
    {
      title: 'Spec check',
      detail:
        "once every ticket is closed: the spec's user stories on main; a ticket per failure",
    },
    { title: 'Close-out', detail: 'README PR for the User to merge; close the tracking issue' },
  ],
};

// Pipeline overview and gates: docs/agents/pipeline.md. Tracker mechanics: docs/agents/issue-tracker.md.

const SPEC = args && args.spec;
if (!Number.isInteger(SPEC)) throw new Error('args.spec must be the tracking issue number');
// Up to two tickets at a time, one per slot (docs/agents/pipeline.md). Each
// ticket has its own worktree, and with it its own builds; each slot runs its
// UI tests on its own simulator. ship-spec's preflight creates the slots'
// simulators past the first with .github/scripts/slot-simulators.sh, which
// names them as this list does.
const SLOT_DEVICES = ['iPhone 17', 'iPhone 17 (slot 2)'];
const PARALLEL = SLOT_DEVICES.length;
// With merging on, a ticket whose PR is green is merged, and the run goes on
// with the tickets that unblocks until the spec has no frontier ticket left.
// A release stays with the User, who tags main.
const MERGE = !(args && args.merge === false);
const MAX_FIX_ATTEMPTS = 3;
const MAX_REVIEW_ROUNDS = 2;
// Extra review rounds that fix only the violations the last round left open.
const VIOLATION_ROUNDS = 1;
const MAX_LAND_ATTEMPTS = 4;
const MERGE_GATE = '.github/scripts/merge-ticket-pr.sh';
const WAIT_FOR_CHECKS = '.github/scripts/wait-for-checks.sh';
const GP = 'general-purpose';
// The roles with their own agent in .claude/agents/; they run on the session's model.
const IMPLEMENTER = 'implementer';
const REVIEWER = 'reviewer';
const VERIFIER = 'verifier';
// Agents that only run commands and report get the cheapest model; the
// hand-off, which writes the PR from a report it is given, a mid one.
const RUN_AND_REPORT = { model: 'haiku', effort: 'low', agentType: GP };
const WRITE_UP = { model: 'sonnet', agentType: GP };

const CHECK_FIELDS = {
  checksPassed: { type: 'boolean', description: '`make check` exited 0 on the final commit' },
  checksOutput: { type: 'string', description: 'tail of the failing output when red, else empty' },
};
const FRONTIER = {
  type: 'object',
  properties: {
    tickets: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          number: { type: 'integer' },
          title: { type: 'string' },
          slug: {
            type: 'string',
            description:
              "kebab-case, at most 5 words, from the title; for a ticket that already has a branch, that branch's slug",
          },
        },
        required: ['number', 'title', 'slug'],
      },
    },
    open: {
      type: 'integer',
      description: 'how many sub-issues of the tracking issue are open, whatever their labels',
    },
  },
  required: ['tickets', 'open'],
};
const IMPLEMENTED = {
  type: 'object',
  properties: {
    worktree: { type: 'string', description: 'absolute path of the ticket worktree' },
    summary: { type: 'string' },
    acceptance: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          criterion: { type: 'string' },
          code: { type: 'string' },
          test: { type: 'string' },
        },
        required: ['criterion', 'code', 'test'],
      },
    },
    ...CHECK_FIELDS,
  },
  required: ['worktree', 'summary', 'acceptance', 'checksPassed', 'checksOutput'],
};
const FIXED = {
  type: 'object',
  properties: { summary: { type: 'string' }, ...CHECK_FIELDS },
  required: ['summary', 'checksPassed', 'checksOutput'],
};
const FINDINGS = {
  type: 'object',
  properties: {
    findings: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          axis: { type: 'string', enum: ['standards', 'spec', 'security'] },
          location: { type: 'string', description: 'file:line, or the spec line quoted' },
          summary: { type: 'string' },
          severity: { type: 'string', enum: ['violation', 'judgement'] },
        },
        required: ['axis', 'location', 'summary', 'severity'],
      },
    },
  },
  required: ['findings'],
};
const VERIFIED = {
  type: 'object',
  properties: {
    criteria: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          criterion: { type: 'string' },
          result: { type: 'string', enum: ['pass', 'fail', 'not-applicable'] },
          evidence: {
            type: 'string',
            description:
              'screenshot path in the worktree, or the test covering a not-applicable criterion',
          },
          note: { type: 'string' },
        },
        required: ['criterion', 'result', 'evidence', 'note'],
      },
    },
  },
  required: ['criteria'],
};
const OPENED = {
  type: 'object',
  properties: {
    url: { type: 'string', description: 'the PR\'s URL, as gh printed it; empty only when there is no PR' },
    draft: { type: 'boolean' },
    problem: {
      type: 'string',
      description: 'when there is no PR, or a step failed: the command, and the message it was refused or failed with',
    },
  },
  required: ['url', 'draft'],
};
const GATED = {
  type: 'object',
  properties: {
    exitCode: { type: 'integer', description: `the exit code of ${MERGE_GATE}` },
    output: { type: 'string', description: 'what it printed, stdout and stderr' },
    issueClosed: {
      type: 'boolean',
      description: 'after a merge, whether the ticket issue reads CLOSED',
    },
  },
  required: ['exitCode', 'output', 'issueClosed'],
};
const FILED = {
  type: 'object',
  properties: {
    issues: {
      type: 'array',
      items: {
        type: 'object',
        properties: { number: { type: 'integer' }, story: { type: 'string' } },
        required: ['number', 'story'],
      },
    },
    dropped: {
      type: 'array',
      description: 'failures not filed, each with the reason',
      items: { type: 'string' },
    },
  },
  required: ['issues', 'dropped'],
};
const README_PR = {
  type: 'object',
  properties: {
    url: { type: 'string', description: 'the PR, or empty when the README needed no change' },
  },
  required: ['url'],
};

// Open sub-issues of the spec at the last frontier read; 0 means every ticket is closed.
let openTickets = null;
let frontierRound = 0;
async function frontierNow() {
  frontierRound++;
  const f = await agent(
    `List the frontier of spec tracking issue #${SPEC}: apply the "Frontier query" in docs/agents/issue-tracker.md exactly and return the tickets in issue-number order. A ticket an earlier run left unfinished already has a branch (\`git ls-remote --heads origin 'ticket/<number>-*'\`): return that branch's part after \`ticket/<number>-\` as its slug, so the run continues there. Also count its open sub-issues, whatever their labels. Read only.`,
    { label: `frontier ${frontierRound}`, phase: 'Frontier', schema: FRONTIER, ...RUN_AND_REPORT }
  );
  if (!f) throw new Error('the frontier agent failed');
  openTickets = f.open;
  return f.tickets;
}

// One merge at a time: each landing sees main with the merges before it.
let mergeQueue = Promise.resolve();
function oneAtATime(fn) {
  const run = mergeQueue.then(fn, fn);
  mergeQueue = run.catch(() => {});
  return run;
}

// What every agent of a slot that may run the UI tests is told: another slot
// may run its own at the same time, on another simulator.
function onTheSimulator(device) {
  return `The simulator: another ticket may run its UI tests at the same time as you, on another simulator. Yours is "${device}". Pass \`DEVICE='${device}'\` to every make target that uses a simulator (\`make e2e\`, \`make run\`), and never touch another simulator. Wherever a command names a simulator, such as \`xcrun simctl\` to seed or to shut one down, give it yours by the UDID \`xcrun simctl list devices booted\` shows for its name, never \`booted\` or \`all\`, which reach the other slot's too.`;
}

async function shipTicket(t, device) {
  const tag = `#${t.number}`;
  const branch = `ticket/${t.number}-${t.slug}`;
  const reviewLog = [];
  let attempts = 0;
  const sim = onTheSimulator(device);

  const impl = await agent(
    `Implement ticket ${tag} "${t.title}".

${sim}

1. Claim it: \`gh issue edit ${t.number} --add-label in-progress\`.
2. Create your worktree from the primary checkout. Run \`git fetch origin\`, then:
   - If an earlier run left the branch \`${branch}\` (locally or as \`origin/${branch}\`), continue from it: \`git worktree add .claude/worktrees/ticket-${t.number} ${branch}\` (git creates the local branch from origin's when only that exists), fast-forward it to \`origin/${branch}\` if that is ahead, then merge \`origin/main\` into it and resolve any conflict so both sides' intent survives.
   - Otherwise: \`git worktree add -b ${branch} .claude/worktrees/ticket-${t.number} origin/main\`.
3. Read the ticket and its spec ("fetch the relevant ticket" in docs/agents/issue-tracker.md), GLOSSARY.md and the ADRs touching the area. If an earlier run opened a PR for the branch (\`gh pr list --head ${branch} --state open\`), read it too: its "Why it is stuck" section says what is left.
4. Build it until every acceptance criterion of the ticket maps to code and a passing test, and \`make check\` is green (this ticket may be the one that creates it).
5. Commit. Pushing and the PR belong to a later stage.`,
    { label: `implement ${tag}`, phase: 'Implement', schema: IMPLEMENTED, agentType: IMPLEMENTER }
  );
  if (!impl)
    return { ticket: t.number, title: t.title, status: 'error', note: 'the implement agent died' };
  const here = `Your worktree: ${impl.worktree} (branch ${branch}).`;

  // Each fix agent starts fresh. The implementer's report tells it what was
  // built and where each criterion lives, so it need not work that out again.
  const implReport = `The implementer's report on ticket ${tag}, from before any fix, so the code may have changed since:\n${impl.summary}\n\nThe acceptance criteria, each with its code and its test:\n${impl.acceptance.map((a) => `- ${a.criterion}\n  code: ${a.code}\n  test: ${a.test}`).join('\n')}`;
  const fix = async (task, label, phaseTitle) => {
    const r = await agent(`${here}\n\n${sim}\n\nTicket ${tag}: ${task}\n\n${implReport}`, {
      label: `fix ${tag} ${label}`,
      phase: phaseTitle,
      schema: FIXED,
      agentType: IMPLEMENTER,
    });
    return r || { summary: 'the fix agent died', checksPassed: false, checksOutput: '' };
  };
  const ensureGreen = async (checks, phaseTitle) => {
    while (!checks.checksPassed && attempts < MAX_FIX_ATTEMPTS) {
      attempts++;
      checks = await fix(
        `\`make check\` is red:\n${checks.checksOutput}\nFind the cause and fix it.`,
        `checks ${attempts}`,
        phaseTitle
      );
    }
    return checks;
  };

  let checks = await ensureGreen(impl, 'Implement');

  let openFindings = [];
  for (
    let round = 1;
    round <= MAX_REVIEW_ROUNDS + VIOLATION_ROUNDS && checks.checksPassed;
    round++
  ) {
    const review = (axis) =>
      agent(
        `${here}\n\nReview round ${round} of ticket ${tag}, axis ${axis}. The change is \`git diff origin/main...HEAD\` (run \`git fetch origin\` first).`,
        {
          label: `${axis.toLowerCase()} ${tag} r${round}`,
          phase: 'Review',
          schema: FINDINGS,
          agentType: REVIEWER,
        }
      );
    const axes = await parallel(
      ['Standards', 'Spec', 'Security'].map((axis) => () => review(axis))
    );
    if (axes.some((a) => !a))
      log(`${tag} review round ${round}: a reviewer died, so its axis is missing`);
    const findings = axes.filter(Boolean).flatMap((a) => a.findings);
    if (!findings.length) {
      openFindings = [];
      break;
    }
    const violations = findings.filter((f) => f.severity === 'violation');
    if (
      round >= MAX_REVIEW_ROUNDS &&
      (!violations.length || round === MAX_REVIEW_ROUNDS + VIOLATION_ROUNDS)
    ) {
      openFindings = findings;
      break;
    }
    // After the regular rounds only the violations are fixed: they block the merge,
    // while judgement findings stay open in the PR for the User.
    const toFix = round < MAX_REVIEW_ROUNDS ? findings : violations;
    const fixed = await fix(
      `fix every review finding below, or state per finding why it is wrong:\n${toFix.map((f) => `- [${f.axis}] ${f.location}: ${f.summary}`).join('\n')}`,
      `review r${round}`,
      'Review'
    );
    reviewLog.push({ round, findings: toFix, fix: fixed.summary });
    checks = await ensureGreen(fixed, 'Review');
  }

  let verify = null;
  while (checks.checksPassed) {
    verify = await agent(
      `${here}\n\n${sim}\n\nCheck ticket ${tag} in the simulator, screenshots in artifacts/verify/${t.number}/ of the worktree. The acceptance criteria:\n${impl.acceptance.map((a) => '- ' + a.criterion).join('\n')}`,
      { label: `verify ${tag}`, phase: 'Verify', schema: VERIFIED, agentType: VERIFIER }
    );
    const failed = verify ? verify.criteria.filter((c) => c.result === 'fail') : null;
    if (failed && !failed.length) break;
    if (attempts >= MAX_FIX_ATTEMPTS) break;
    attempts++;
    const fixed = await fix(
      failed
        ? `the simulator check failed these acceptance criteria. Make them pass, and add or fix the UI test that covers each one:\n${failed.map((c) => `- ${c.criterion}: ${c.note} (${c.evidence})`).join('\n')}`
        : 'the simulator check could not run. Make `make e2e` build the app and run its UI tests.',
      `verify ${attempts}`,
      'Verify'
    );
    checks = await ensureGreen(fixed, 'Verify');
  }

  const verified = Boolean(verify) && verify.criteria.every((c) => c.result !== 'fail');
  const openViolations = openFindings.filter((f) => f.severity === 'violation');
  const stuck = !checks.checksPassed || !verified || openViolations.length > 0;
  const report = {
    summary: impl.summary,
    acceptance: impl.acceptance,
    reviewLog,
    openFindings,
    checks: { passed: checks.checksPassed, output: checks.checksOutput },
    verification: verify ? verify.criteria : 'the simulator check did not run',
    fixAttempts: attempts,
  };

  const opened = await agent(
    `${here} Begin every Bash command with \`cd ${impl.worktree} &&\`.\n\nHand off ticket ${tag}.

1. Push: \`git push -u origin ${branch}\`.
2. Screenshots: put artifacts/verify/${t.number}/*.png under verify/${branch}/ on the \`screenshots\` branch (create it as an orphan branch if missing) through a separate temporary worktree, push, and remove that worktree. Never switch the branch of the primary checkout or of the ticket worktree: the primary checkout stays on main for every other agent. Another ticket's hand-off may push to that branch at the same time: when the push is rejected, fetch, rebase onto \`origin/screenshots\` and push again. Embed each image in the PR as https://github.com/<owner>/<repo>/raw/screenshots/verify/${branch}/<file>, wrapped in a link to its file page https://github.com/<owner>/<repo>/blob/screenshots/verify/${branch}/<file>, and name it in its table cell as a Markdown link to that page too.
3. Open the PR against main. Title: one Conventional Commit subject for the whole ticket. Body sections: Summary; Acceptance criteria (table: criterion, code, test, screenshot); Review (open findings first with your view on each, then the fixed findings per round); Verification (commands and results); then \`Closes #${t.number}\`, which ends the body: no footer and no attribution line (CLAUDE.md). Write the body to a file first, and run \`gh pr create\` (or \`gh pr edit\`) as a command of its own, with nothing chained after it.
   If an earlier run already opened a PR for the branch (\`gh pr list --head ${branch} --state open\`), update that one instead of opening another: replace its title and body, and remove its needs-human label.
${
  stuck
    ? `   The ticket is stuck: open the PR as a draft (or turn the existing one into a draft with \`gh pr ready --undo\`) with a "Why it is stuck" section first (what failed, what was tried, and each review violation still open), add the label needs-human to the PR and to issue ${tag}, and remove in-progress from the issue.`
    : '   Open it ready for review (an existing draft: `gh pr ready`).'
}
4. Remove the ticket worktree from the primary checkout, keeping the branch: \`git worktree remove ${impl.worktree}\` (this one command runs without the cd prefix). Never with \`--force\`: when git refuses, leave the worktree and say why in \`problem\`.

Return the PR's URL as \`gh\` printed it. When a step is refused or fails, as a command the permission check denies, and you cannot open the PR, stop: return an empty \`url\`, and in \`problem\` the command and its message word for word. The run then ends the ticket with that problem; it never lands a PR it has no URL for.

Report data for the PR body:
${JSON.stringify(report, null, 2)}`,
    { label: `hand-off ${tag}`, phase: 'Hand-off', schema: OPENED, ...WRITE_UP }
  );

  const result = {
    ticket: t.number,
    title: t.title,
    status: stuck ? 'needs-human' : 'ready',
    pr: opened ? opened.url : null,
    openFindings: openFindings.length,
    fixAttempts: attempts,
  };
  // A hand-off that opened no PR ends the ticket as an error: the next run
  // continues from its pushed branch. Landing it would run the gate on no PR.
  const opening = /\/pull\/(\d+)$/.exec((opened && opened.url) || '');
  if (!opening) {
    const why = (opened && opened.problem) || 'the hand-off agent gave no reason';
    return { ...result, status: 'error', pr: null, note: `the hand-off opened no PR: ${why}` };
  }
  if (stuck || !MERGE) return result;
  const pr = Number(opening[1]);
  const landed = await oneAtATime(() => land(t, pr, branch, sim));
  return { ...result, status: landed.merged ? 'merged' : 'needs-human', note: landed.note };
}

// Lands a ready PR through the merge gate. A conflict goes to the
// resolve-conflicts agent, a red check to a fix agent; then the gate runs again.
async function land(t, pr, branch, sim) {
  const tag = `#${t.number}`;
  let note = '';
  for (let attempt = 1; attempt <= MAX_LAND_ATTEMPTS; attempt++) {
    const gated = await agent(
      `Land PR #${pr} of ticket ${tag} from the primary checkout. Change nothing, fix nothing: run and report.

0. The primary checkout stays on main. If \`git branch --show-current\` prints another branch, run \`git switch main\` and say so in your output; if git refuses, report its message and stop.
1. Wait for its checks to finish: run \`bash ${WAIT_FOR_CHECKS} ${pr}\` with the Bash tool's timeout at its maximum, 600000 ms. It returns within 10 minutes. While it exits 8, a check is still pending: run it again, and repeat until it exits with another code. Never run it in the background or wait with Monitor: nobody reads a wait that outlasts your report, and the gate in step 2 must run before you report. Exit 1 means a check failed; that is a result, not an error.
2. Run the merge gate exactly as \`${MERGE_GATE} ${pr}\`, whatever step 1 ended with, and note its exit code and output. Never merge any other way.
3. If it exited 0, wait until \`gh issue view ${t.number} --json state\` reads CLOSED, polling every 10 seconds for at most 2 minutes, then \`gh issue edit ${t.number} --remove-label in-progress\`.`,
      { label: `land ${tag} ${attempt}`, phase: 'Land', schema: GATED, ...RUN_AND_REPORT }
    );
    if (!gated) {
      note = 'the land agent died';
      continue;
    }
    note = gated.output;
    if (gated.exitCode === 0) {
      if (!gated.issueClosed)
        log(`${tag} merged, but its issue did not read CLOSED within 2 minutes`);
      log(`${tag} merged`);
      return { merged: true, note: '' };
    }
    if (gated.exitCode === 2) {
      await agent(
        `Resolve the merge conflicts of PR #${pr} (ticket ${tag}, branch ${branch}) against main.\n\n${sim}`,
        {
          label: `conflicts ${tag} ${attempt}`,
          phase: 'Land',
          agentType: 'resolve-conflicts',
        }
      );
    } else if (gated.exitCode === 4) {
      await agent(
        `A check of PR #${pr} (ticket ${tag}) failed in CI. Gate output:\n${gated.output}

${sim}

1. Create your worktree: \`git fetch origin && git worktree add .claude/worktrees/ticket-${t.number} ${branch} && git -C .claude/worktrees/ticket-${t.number} merge --ff-only origin/${branch}\`.
2. Read the failed job's log: \`gh pr checks ${pr}\` names the run, \`gh run view <run> --log-failed\` shows it. Find the cause and fix it. A failure that depends on the date or on timing is a test bug: fix the test.
3. Once \`make check\` is green and the fix committed, push with \`git push origin ${branch}\`.
4. Remove the worktree from the primary checkout: \`git worktree remove .claude/worktrees/ticket-${t.number}\`.`,
        { label: `fix ${tag} ci ${attempt}`, phase: 'Land', schema: FIXED, agentType: IMPLEMENTER }
      );
    } else if (gated.exitCode === 1) {
      // Refused for good. Any other code, 3 and 5 as well as a report
      // without a real exit code from a land agent cut short, is tried again.
      break;
    }
  }
  await agent(
    `PR #${pr} of ticket ${tag} could not be merged. Last merge-gate output:\n${note}\n\nAdd the label needs-human to the PR and to issue ${tag}, remove in-progress from the issue, and comment on the PR why it was not merged, quoting that output.`,
    { label: `stuck ${tag}`, phase: 'Land', ...RUN_AND_REPORT }
  );
  return { merged: false, note };
}

// A pool of PARALLEL slots. Whenever a
// ticket finishes, the frontier is read again and free slots take the tickets
// that have joined it, such as those a merge unblocked.
const results = [];
const started = new Set();
const running = new Map();
const freeSlots = Array.from({ length: PARALLEL }, (_, i) => i);
async function fill() {
  const fresh = (await frontierNow()).filter((t) => !started.has(t.number));
  for (const t of fresh) {
    if (!freeSlots.length) break;
    const slot = freeSlots.shift();
    started.add(t.number);
    log(`Shipping #${t.number} ${t.title}`);
    const done = shipTicket(t, SLOT_DEVICES[slot])
      .catch(() => null)
      .then((r) => {
        freeSlots.push(slot);
        running.delete(t.number);
        results.push(
          r || { ticket: t.number, title: t.title, status: 'error', note: 'the ticket run failed' }
        );
      });
    running.set(t.number, done);
  }
  const waiting = fresh.length - fresh.filter((t) => started.has(t.number)).length;
  if (waiting) log(`${waiting} frontier ticket(s) wait for a free slot (parallel=${PARALLEL})`);
}

// Once every ticket is closed, the spec is checked as a whole on main: tickets
// checked one by one on their branches can still break each other as they merge.
// A confirmed failure becomes a ticket for the next run; a clean check closes the spec out.
async function finishSpec() {
  phase('Spec check');
  const check = await agent(
    `Check spec tracking issue #${SPEC} as a whole on the current main.

1. Read the tracking issue and the spec file it links. Its user stories are your criteria.
2. Create your worktree on main: \`git fetch origin && git worktree add --detach .claude/worktrees/spec-${SPEC} origin/main\`.
3. Check every user story in the simulator. Put the screenshots in artifacts/verify/spec-${SPEC}/ of the primary checkout, as an absolute path, so that they outlive the worktree. A story without a surface on the screen, such as work the app does in the background, is not-applicable, naming the test that covers it.
4. Remove the worktree from the primary checkout: \`git worktree remove .claude/worktrees/spec-${SPEC}\`.`,
    { label: `spec check #${SPEC}`, phase: 'Spec check', schema: VERIFIED, agentType: VERIFIER }
  );
  if (!check) {
    log(`The check of spec #${SPEC} on main did not run`);
    return { specCheck: null };
  }
  const count = (result) => check.criteria.filter((c) => c.result === result).length;
  const specCheck = {
    pass: count('pass'),
    fail: count('fail'),
    notApplicable: count('not-applicable'),
    filed: [],
    dropped: [],
  };
  const failed = check.criteria.filter((c) => c.result === 'fail');
  if (failed.length) {
    const filed = await agent(
      `The check of spec #${SPEC} on main failed these user stories:
${failed.map((c) => `- ${c.criterion}: ${c.note} (${c.evidence})`).join('\n')}

Confirm each one on main first: read its screenshots, and the code and tests behind the story. Drop a failure that lies in the check rather than in the app, and say why. File each confirmed one as a ticket of the tracking issue, as "Tickets" in docs/agents/issue-tracker.md says, with the issue template of the to-tickets skill: Parent #${SPEC}; What to build: the story, and what the app does instead on main; Acceptance criteria: the story holds in the simulator on main, and a UI test covers it; Blocked by: None (can start immediately). Attach it as a sub-issue and label it ready-for-agent.`,
      { label: `file failures #${SPEC}`, phase: 'Spec check', schema: FILED, agentType: GP }
    );
    if (!filed) {
      log(
        `Filing the failures of spec #${SPEC} failed: ${failed.length} user stories fail on main`
      );
      return { specCheck };
    }
    specCheck.filed = filed.issues;
    specCheck.dropped = filed.dropped;
    if (filed.issues.length) {
      log(
        `Spec #${SPEC} fails ${filed.issues.length} user stories on main; their tickets wait for the next /ship-spec run`
      );
      return { specCheck };
    }
  }
  return { specCheck, closeOut: await closeOut(specCheck) };
}

async function closeOut(specCheck) {
  phase('Close-out');
  const readme = await agent(
    `Every ticket of spec #${SPEC} is merged and the check on main passed. Bring README.md up to date with the spec.

1. Create your worktree on main: \`git fetch origin && git worktree add --detach .claude/worktrees/readme-spec-${SPEC} origin/main\`.
2. Read the spec the tracking issue links, and README.md. The README is for a visitor of the repo: what the app is, how it is built, and how to run it. Add what this spec gives the app and correct what it made untrue, in the README's own voice, without ticket detail or code.
3. If the README needs no change, remove the worktree and report no PR.
4. Otherwise \`git switch -c docs/readme-spec-${SPEC}\`, commit as \`docs(readme): <what changed>\`, push the branch, and open a PR against main with the same title. Its body says what changed and refers to #${SPEC} without closing it. The User merges it.
5. Remove the worktree from the primary checkout, keeping the branch.`,
    { label: `readme #${SPEC}`, phase: 'Close-out', schema: README_PR, agentType: IMPLEMENTER }
  );
  const readmePr = readme && readme.url ? readme.url : null;
  const readmeNote = readmePr
    ? `The README update waits for the User in ${readmePr}.`
    : readme
      ? 'The README needed no change.'
      : 'The README update failed and is left to the User.';
  const dropped = specCheck.dropped.length
    ? ` ${specCheck.dropped.length} failed stories were the check's own mistakes: ${specCheck.dropped.join('; ')}.`
    : '';
  // The script writes the comment, so that no agent names the spec: one that
  // knew only the tracking issue's number once called spec 0003 "spec 0001".
  const comment = `Every ticket of this spec is merged into main. In the simulator, ${specCheck.pass} user stories pass, and ${specCheck.notApplicable} are covered by tests alone.${dropped} ${readmeNote}`;
  const closed = await agent(
    `Close spec tracking issue #${SPEC} with \`gh issue close ${SPEC} --comment <comment>\`, where <comment> is exactly the text between the two lines of dashes below, changed in nothing. Pass it with a quoted heredoc, so that no shell expands it. Then report whether \`gh issue view ${SPEC} --json state\` reads CLOSED.\n\n---\n${comment}\n---`,
    {
      label: `close #${SPEC}`,
      phase: 'Close-out',
      schema: { type: 'object', properties: { closed: { type: 'boolean' } }, required: ['closed'] },
      ...RUN_AND_REPORT,
    }
  );
  return { readmePr, closed: Boolean(closed && closed.closed) };
}

phase('Frontier');
await fill();
if (!running.size) log(`Spec #${SPEC} has no frontier ticket`);
while (running.size) {
  await Promise.race(running.values());
  if (MERGE) await fill();
}
results.sort((a, b) => a.ticket - b.ticket);
if (!MERGE) return { spec: SPEC, results };
if (openTickets !== 0) {
  log(
    `Spec #${SPEC} still has ${openTickets} open ticket(s), so its check on main waits for a later run`
  );
  return { spec: SPEC, results };
}
return { spec: SPEC, results, ...(await finishSpec()) };
