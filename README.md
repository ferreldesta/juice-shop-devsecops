# juice-shop-devsecops

A DevSecOps pipeline built step by step on [OWASP Juice Shop](https://github.com/juice-shop/juice-shop), a deliberately vulnerable web application.

I run each scanner by hand and triage its output before adding it to CI. For every tool I record what it finds and what it misses.

> This repository is a copy of OWASP Juice Shop with my security work on top. The application code and its commit history belong to the upstream project; my part is the pipeline, the notes and the reports listed below. The original documentation is in the [upstream README](https://github.com/juice-shop/juice-shop#readme).
>
> Based on a frozen snapshot of OWASP Juice Shop at commit `717f5efa8` (v20.3.0+7).
>
> Juice Shop is intentionally insecure. Do not deploy it on a reachable network.

## Status

| Phase | Scope | Status |
|---|---|---|
| 0 | Setup: full-history clone, Docker image bound to `127.0.0.1`, Dockerfile review | Done |
| 1 | Run each scanner by hand and triage the results | Done |
| 2 | GitHub Actions: five jobs across four tools | [Done](https://github.com/ferreldesta/juice-shop-devsecops/actions/runs/49216215190) |
| 3 | SARIF upload, a required Semgrep PR gate, and Gitleaks and Trivy failure tests | [Done](evidence/phase3/README.md) |
| 4 | Bash script that parses scanner output and decides pass or fail | Planned |
| 5 | STRIDE threat model and a manual code review report | Planned |
| 6 | Small vulnerable API of my own, with CWE-labelled ground truth | Planned |

## Tools

| Tool | Category | What it scans |
|---|---|---|
| [gitleaks](https://github.com/gitleaks/gitleaks) | Secret scanning | Every commit on every ref, including deleted files |
| [Semgrep](https://semgrep.dev) | SAST | TypeScript source, GitHub Actions workflows and Terraform, with `p/typescript` and `p/owasp-top-ten`. CI saves JSON and SARIF from one scan. |
| [Trivy](https://trivy.dev) | SCA and misconfiguration | npm dependencies (`trivy fs`) and the built container image (`trivy image`). CI runs them as two parallel jobs. |
| [OWASP ZAP](https://www.zaproxy.org) | DAST | The running app, with beta passive rules installed at build time on a custom ZAP image |

## Phase 1 findings

- gitleaks found an SSH private key that Vagrant generated and someone committed in 2017, then deleted the same day. The key is still in history, so the fix is to rotate it and check whether it was used. Rewriting history comes after that.
- `routes/search.ts` builds a raw Sequelize query from `req.query.q`. The input is cut to 200 characters first, which still leaves room for a UNION payload.
- Semgrep parsed five files with known bugs and reported nothing for them. They were not parse errors; no rule matched. The bugs include an IDOR, a NoSQL operator injection (`{"id": {"$ne": -1}}`) against a MarsDB call that no rule covers, and a hidden route protected only by obfuscation in the frontend.
- The first `trivy fs` run reported zero npm CVEs and exited 0. The repo has no lock file, so Trivy had nothing to read.
- A CRITICAL `crypto-js` CVE about weak PBKDF2 defaults arrives through `pdfkit`. `pdfkit` uses `crypto-js` for MD5, RC4, AES and SHA256, never PBKDF2, so I rated it low priority while keeping it as an open finding.
- On an `--internal` Docker network, ZAP could not download its beta passive rules. Four rules disappeared with no error and the exit code stayed the same. In Phase 2 I built a ZAP image with those rules installed and ran it with `-silent`.
- ZAP's beta rule 10110 flagged 10 `bypassSecurityTrust` calls in the Angular bundle. Two of them are real XSS sinks in `search-result.component.ts`, and Semgrep reported none of them. A DAST pattern rule found a lead that SAST missed.
- A 403 page leaks an Express stack trace with the install path and the exact location of the file filter. ZAP crawled it but raised nothing, because its error-disclosure patterns cover PHP, Java and ASP.NET, not Node.js.
- The tools disagree on exit codes. gitleaks returns 1 for a leak and also for a tool error. Semgrep and Trivy return 0 on findings unless told otherwise. ZAP baseline returns 1 for FAIL, 2 for WARN and 3 for errors. The Phase 3 gate has to handle each one separately: `--exit-code 2` for gitleaks and Trivy so a finding never looks like a crash, and `--error` for Semgrep.

## Phase 2 findings

- Gitleaks missed a Vagrant key that the local scan found. The key was on a ref I only had locally, so the runner could not fetch it even with full history enabled.
- I set a dedicated exit code for Gitleaks findings so CI can warn on leaks and fail on scanner errors.
- I pin the Semgrep image by digest so a tag update cannot change the scanner in CI. The digest does not pin the Semgrep rules. They are downloaded on every run, so a finding can disappear without any code change and look fixed.
- The first Semgrep run failed when it tried to write to a directory the container user could not access. I set `HOME=/tmp` so the scanner could write its log and settings.
- The crash returned exit code `1`, which Semgrep also uses for findings. I require both reports to exist and be nonempty before treating exit code `0` or `1` as a completed scan.
- The repo has no lock file, so the Trivy job generates one with `--ignore-scripts`. The runner's default npm 10 crashed on the frontend lock file, while npm 12 on my laptop did not. I pinned Node 24 with `actions/setup-node`.
- `trivy image` falls back to remote registries when an image is not found locally. A typo could scan someone else's image and still produce a normal report. I limit it to the local Docker daemon with `--image-src docker`.
- I kept Trivy's secret scanner despite the overlap with gitleaks. In the image it found a private key in `build/lib/insecurity.js`, a compiled file that is not in Git, so gitleaks cannot see it.
- I verified that four beta rules ran by checking their alert IDs in the ZAP reports from PR #6 and the merge to master. Both local scans returned `2`, even when the rules were missing.

## Phase 3 evidence

The Semgrep PR gate fails on new ERROR findings compared with the base commit. GitHub requires this check before merging into `master`. I also verified finding-based failures in Gitleaks and both Trivy jobs, then restored their report-only mode after the experiment.

[![PR #13 showing the failed required Semgrep check and disabled merge button](evidence/phase3/05-required-check-blocks-merge.png)](evidence/phase3/README.md)

[View all five screenshots and their GitHub Actions runs](evidence/phase3/README.md).

## Notes

- [NOTES.en.md](NOTES.en.md): a short summary of what I learned in Phases 0 and 1. The Indonesian original is [NOTES.md](NOTES.md).
- Details per tool, in Indonesian: what each tool found, how I analysed it, and what I took from it.
  - [Setup](notes/setup.md)
  - [gitleaks](notes/gitleaks.md)
  - [Semgrep](notes/semgrep.md)
  - [Trivy](notes/trivy.md)
  - [ZAP](notes/zap.md)
  - [GitHub Actions](notes/ci.md)

I keep raw local scanner output out of Git. `reports/raw/` is in `.gitignore` because the raw gitleaks report contains secrets in clear text. I will commit only redacted reports and summaries.
