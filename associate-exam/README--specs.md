# Terraform Associate practice exam – specification

Use this spec when generating a new practice-exam HTML file in this folder. The reference implementation is `terraform-associate--2026-12-08--rev1.html`. When this spec and that file disagree, update one of them so they match.

Pattern from the grade3 assessment guide (`/stale-storage/GitHub/grade3/README.md`): one self-contained HTML file, inline CSS and JavaScript, no CDN, no external fonts or images. Results stay in the browser until the user saves a result file.

- https://www.dumpsbase.com/freedumps/hashicorp/terraform-associate
- https://certyiq.com/papers/hashicorp/terraform-associate/1
- https://www.itexams.com/exam/Terraform-Associate

## 1. Exam facts

### 1.1 Verified (HashiCorp pages, read 2026-12-08)

Sources:
- Certification page: https://developer.hashicorp.com/certifications/terraform-associate
- Exam content list (004): https://developer.hashicorp.com/terraform/tutorials/certification-004/associate-review-004
- Sample questions (004): https://developer.hashicorp.com/terraform/tutorials/certification-004/associate-questions-004

| Item | Value |
|---|---|
| Version | Terraform Associate (004), tests Terraform 1.12 |
| Duration | 60 minutes ("an hour-long" exam) |
| Delivery | Online proctored, English |
| Question types | True or false, multiple choice (one answer), multiple answer ("Pick the N correct responses") |
| Fee | USD 70.50 plus local taxes and fees; no free retake |
| Validity | 2 years |
| Objectives | 1 IaC with Terraform; 2 Terraform fundamentals; 3 Core workflow; 4 Terraform configuration; 5 Modules; 6 State management; 7 Maintain infrastructure; 8 HCP Terraform |
| New in 004 | 4f depends_on and create_before_destroy; 4g custom conditions; 4h ephemeral values and write-only arguments; 8c HCP Terraform workspaces and projects |

Sample-question style from the official page:
- True or false: 2 options, "True" and "False".
- Multiple choice: 4 options in the examples, one correct answer.
- Multiple answer: 5 options, stem "Pick the 2 correct responses below".
- "The exam questions are not intended to trick you."

### 1.2 Not published (do not state as fact)

- **Number of questions.** The official pages do not give it. The practice file uses **57**, which is the figure the user asked to match. Keep it as an assumption until confirmed.
- **Passing score.** Not on the official pages. The practice file uses **70%** as a practice threshold only. Label it that way in the page (it does).
- **Objective weights and per-type counts.** Not published. Do not invent them.
- Objective sub-letters (1a, 2a, …) are listed on the content page. The practice file tags questions by objective number only.

### 1.3 Version note

The 003 study guide is older. The official page says candidates after 2026-01-08 should study the 004 materials. The practice file follows 004.

## 2. File naming and location

```
terraform-associate--<yyyy>-<mm>-<dd>--rev<n>.html
```

- `<yyyy>-<mm>-<dd>`: date generated, two-digit month (e.g. `2026-12-08`). This differs from the grade3 pattern (`2026-dec-08`), because the user asked for `YYYY-MM-DD`.
- `--rev1`: first revision. Use `--rev2`, `--rev3`, … for later revisions.
- Example: `terraform-associate--2026-12-08--rev1.html`
- Save to `associate-exam/` in this repo.
- Never rename or edit a file the user has already saved. Create a new file instead.

## 3. Page structure

- **Top bar** (`<nav class="topbar">`, sticky): **Exam** and **My Results** tabs, **Timed exam (60 min)** checkbox, timer (`id="timer"`), **Save progress** (`id="save-all"`), status line (`id="topbar-status"`). The bar must not sit inside an `overflow:hidden` element.
- **Exam view** (`section#view-exam`):
  - Student name input `id="name"`, default `Ajay`. Blank shows `Student`.
  - Date and time of attempt `id="exam-when"` (`datetime-local`), pre-filled on load with `localNowValue()`. Not restored from a draft. Submit is blocked when empty.
  - Questions `Question N of 57`, each with its objective line and a type label.
  - Buttons: **Submit exam** (`id="submit"`), **Clear answers** (`id="clear"`; becomes **Start new attempt** after submit), status `id="draft-status"`.
  - Result panel `id="result"`.
- **My Results view** (`section#view-history`): summary table, attempts table (newest first, with a View button), detail card, **Download results (.json)**, **Clear all results** (asks first), **Import results file** (`id="import-file"`, status `id="import-status"`).
- **Lock overlay** (`id="lock"`): shown when the timer reaches 00:00.

## 4. Question format

Each question is an object in the `QUESTIONS` array:

| Field | Required | Meaning |
|---|---|---|
| `obj` | yes | Objective number 1–8 |
| `type` | yes | `tf`, `mcq` or `multi` |
| `q` | yes | Question text |
| `options` | mcq, multi | Option strings (tf uses "True", "False" automatically) |
| `answer` | tf, mcq | Index of the correct option (tf: 0 = True, 1 = False) |
| `answers` | multi | Indices of all correct options. The count is the number to pick, shown as "Pick the N correct responses below" |
| `explain` | yes | One or two sentences, shown after submit |

Scoring: `tf` and `mcq` are correct when the index matches. `multi` is correct only when the chosen set equals `answers` exactly (no partial credit, as in the official sample wording). Unanswered counts as wrong.

Question numbering: `Question N of 57`, in array order. Real exam numbering is sequential, so keep it that way.

## 5. Timer and lock (required in timed mode)

- The checkbox starts a 60-minute countdown (`TIME_LIMIT_MIN = 60`). Unchecking it stops the clock. Once a timed attempt has been submitted, the checkbox cannot change.
- The end time (`timerEnd`, epoch ms) is stored in the draft, so reloading does not reset the clock.
- Below 5 minutes the timer turns red (`.urgent`).
- **At 00:00:** the lock overlay appears, progress is saved, and the attempt is submitted automatically with `autoSubmitted: true`. Unanswered questions score as wrong. The result file downloads.
- **On load:** if the stored `timerEnd` has passed, the page locks and auto-submits immediately.
- After submit, inputs are disabled. **Start new attempt** clears the draft and timer and keeps the earlier results.

## 6. Progress (save and restore)

- Auto-save on every answer change. Status: "Auto-saved at HH:MM".
- **Save progress** (top bar) saves immediately: "All progress saved at HH:MM. You can leave and come back later."
- Draft key: `DRAFT_PREFIX + "exam"` where `DRAFT_PREFIX = "ajay-terraform-associate-draft-v1-" + ASSESSMENT_ID + "-"`. Including the assessment id stops drafts from one file restoring into another.
- Draft value: `{ savedAt, student, timed, timerEnd, answers }`. Answers: index, array of indices for multi, or `null`.
- Draft removed on submit and on Clear answers.
- All `localStorage` calls wrapped in `try/catch`. On failure: "Could not save progress in this browser."

## 7. Submit, scoring and answers

- Manual submit with unanswered questions asks for confirmation. Manual submit with no date shows `Please enter the date and time before submitting.`
- Score: `score` correct, `total` = 57, `pct` = rounded percentage.
- **Answers are shown only after submit.** Each question card gets a green or red border, a Correct/Incorrect line, the user's answer, the correct answer (when wrong) and the explanation.
- Result panel: score, a band against the 70% practice threshold, a per-objective table (correct / total), and a note when the submit was automatic.
- No pass/fail text beyond the threshold note.

## 8. Results storage, download and import

- Storage key: `STORE_KEY = "ajay-terraform-associate-results-v1"`, a JSON array of attempts.
- Attempt: `{ id (Date.now), assessmentId, student, chapter: "exam", chapterTitle, enteredAt, submittedAt, timed, autoSubmitted, score, total, pct, items }`. Item: `{ no, objective, question, given, correct, ungraded, correctAnswer, explain }`.
- **On submit** a result file downloads automatically: `<ASSESSMENT_ID>--<student>--<enteredAt with : and T replaced by ->.json`, e.g. `terraform-associate--2026-12-08--rev1--Ajay--2026-12-08-09-30.json`. Content: `{ format: "assessment-result", version: 1, assessmentId, attempts: [attempt] }`.
- The result file is saved to `associate-exam/results/` (suggested, not created by the page). Commit it only after the privacy check in section 11.
- **Import** accepts a result file, a plain attempt array, or a Download results file. Rules: invalid JSON is rejected with a message, attempts with another `assessmentId` are rejected with a count, attempts whose `id` is already stored are skipped (no duplicates).
- **Clear all results** asks first.

## 9. Code rules (from the grade3 spec, section 9)

- Helper functions are function declarations, placed before use. No `const` helper is used inside the data array.
- One delegated `click` listener for `data-view-attempt`. Form and button listeners attached directly after the elements exist.
- The submit path calls the download synchronously, so the browser treats it as a user action. Auto-submit runs from the timer, so the download there is not a user gesture; some browsers may block it. The results are still saved in the browser and in My Results, and the user can use **Download results**.
- Escape all question and user text with `escapeHtml`.
- Use `localNowValue()` for `datetime-local` defaults, not `toISOString()`.

## 10. Build checklist

1. **Syntax:** extract the `<script>` block and run `node --check`.
2. **Data:** 57 questions; every `mcq`/`tf` `answer` is a valid index; every `multi` `answers` index is valid and has at least 2 entries; every question has `explain`; objective counts are 5 / 6 / 7 / 12 / 6 / 6 / 6 / 9 (sum 57).
3. **Browser simulation** (jsdom, installed outside the repo): 57 questions rendered; date prefilled; autosave; Save progress message; restore in a new window; tab switch; blank-date block; submit scoring; answers shown after submit; result file name; My Results and View; import (duplicate, other id, invalid JSON, fresh browser); blank name shows Student; expired timer auto-submits on load; live countdown.
4. **No external references:** the page loads nothing external (no CDN, fonts, images or scripts). A quiz option may show a URL as example text (rev1 has one: a git module source in question 33); that is text, not a request.
5. **Report:** list the checks run, and say the page has **not** been tested in a real browser. Ask the user to try one attempt, including timed mode.

Last run (2026-12-09 rev1): syntax OK; data check OK (57 questions, objective counts 5/6/7/12/6/6/6/9, no errors); jsdom simulation 34 of 34 checks passed. The page was not opened in a real browser.

Earlier run (2026-12-08 rev1): syntax OK; data check OK; jsdom simulation 29 of 29 checks passed.

## 11. Privacy and content rules

- Result files hold the student's name, answers and times. Committing them puts them in git history. Before the first commit, check that the repository is private (this repo is a personal learning repo; confirm before committing results).
- Questions cover Terraform 1.12 and the 004 objectives only. Keep them accurate to current docs. Do not copy questions from exam dumps or any non-public source.
- Official sample questions (developer.hashicorp.com, 004 sample page) may be read for style, difficulty and format. Do not copy them into an assessment. Write new questions in the same style, and check that no stem repeats an earlier file (rev2 check: 0 overlaps with 2026-12-08 rev1 and 2026-12-09 rev1). Third-party practice sites and Udemy/Scribd/Medium question sets are not used.
- Explanations: one or two sentences. Keep wording neutral; the official sample page says questions are not meant to trick.

## 12. Open points

- Confirm the real question count and passing score from the official exam guide before treating the 57 and 70% figures as exam facts.
- Confirm the student name default. Section 3 says `Ajay`, but both generated files use `Saanvi` (name input, draft and store keys). The files follow `Saanvi` until you say otherwise.
- Confirm the file name: the user asked for `README-specs.md`; the existing file is `README--specs.md` (double dash), which this spec now uses. Rename if the single-dash name is wanted.

## 13. Change log

- **2026-12-09 rev2:** `terraform-associate--2026-12-09--rev2.html`. 57 questions written in the style of the official 004 sample page (true/false, multiple choice, pick-N, short code snippets), not copied from it. No stems repeat the earlier files. Checks: syntax OK, data OK, jsdom 34 of 34.
- **2026-12-09:** new revision `terraform-associate--2026-12-09--rev1.html` with 57 new questions on the same 8 objectives and counts. Same page code as 2026-12-08 rev1, with a new assessment id. Student name default kept as `Saanvi` (as in the 2026-12-08 file), not `Ajay` as this spec's section 3 first said; the spec's name wording is still open (see section 12).
- **Spec 1 (2026-12-08):** first version for the Terraform Associate practice exam. Verified the 004 facts (60 min, multiple choice / true-false / multiple answer, objectives 1–8) from HashiCorp pages. Marked the question count and passing score as unverified. Added the timed mode with auto-lock and auto-submit, progress save and restore, result file download, import, and the answers-after-submit rule. Reference file: `terraform-associate--2026-12-08--rev1.html`.
