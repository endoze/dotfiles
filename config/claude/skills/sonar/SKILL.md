---
name: sonar
description: Read SonarQube Cloud results for a pull request with the `sonar` CLI and SONAR_TOKEN, and resolve its findings in the repo. Use when a PR's Sonar check fails or reports a quality gate, a rating, an issue or a security hotspot, or when asked why Sonar flagged something.
---

# Sonar

The `sonar` CLI reads `SONAR_TOKEN` from the environment. Run it from the repo root, where `sonar-project.properties` supplies the project key; elsewhere pass `-p <key>` (that file's `sonar.projectKey`, or the `id=` in the Sonar comment's dashboard link on the PR).

## Reading a pull request

1. Gate verdict and the findings behind each failing condition: `sonar qg status --pull-request <n> --format json`. The `breakdown` lists file, line and rule per condition; `--all` adds the passing ones.
2. Issues: `sonar list issues --pull-request <n> --format table`.
3. Security hotspots, which `list issues` leaves out: `sonar api get "/api/hotspots/search?projectKey=<key>&pullRequest=<n>"`.
4. A rule's rationale: `sonar api get "/api/rules/show?key=<rule>&organization=<org>"` (`sonar.organization` in `sonar-project.properties`).
5. Check whether the PR wrote each flagged line (`jj diff -r <bookmark> <file>`). Sonar counts every line of a touched file as new code, so a finding can predate the PR; report which it is.

Reading is done when every failing condition is traced to its findings, each with file, line, rule, and whether the PR introduced it.

## Resolving findings

Every exception lives in the repo's `sonar-project.properties`, where review and history see it, and the code itself stays free of Sonar markers. Resolving is done when the next analysis shows the gate green and every finding is fixed in code or excused in that file.

- **Fix it** in the code first.
- **Excuse it in `sonar-project.properties`** when the flagged code is the intended design: add a `sonar.issue.ignore.multicriteria` entry scoped to that one file and rule, with a comment above it giving the reason. Number the entries and append the new id to the `sonar.issue.ignore.multicriteria` list:

  ```properties
  sonar.issue.ignore.multicriteria=e1
  # Muninn deletes media after 28 days; versioning would keep deleted media longer.
  sonar.issue.ignore.multicriteria.e1.ruleKey=terraform:S6412
  sonar.issue.ignore.multicriteria.e1.resourceKey=environments/gcp-production/app-muninn.tf
  ```
- **Security hotspots** get fixed in code. If one is the intended design, take it to the user.

Hard guardrail: Sonar's issue and hotspot status changes only through the repo. Never mark anything Accepted, False positive, Won't fix, Safe or Reviewed, on the website or through `sonar api` (`/api/issues/do_transition`, `/api/hotspots/change_status`), and never offer it as an option.
