# Phase 3 — Security gate verification

I verified how scanner findings become failing GitHub Actions checks and how a required check prevents merging. All tests ran against the deliberately vulnerable OWASP Juice Shop project.

The full Semgrep scan continues to upload SARIF to GitHub Code Scanning. The Semgrep PR gate checks for new ERROR findings, and GitHub requires it for merges into `master`. Gitleaks and Trivy were tested using existing findings and returned to report-only mode after the experiment.

## 3.2 — Semgrep PR gate

The custom rule detected a harmless marker, reported one blocking finding and returned exit code 1. The other jobs passed. [Failed check in PR #11](https://github.com/ferreldesta/juice-shop-devsecops/actions/runs/50043075326/job/154269995870).

![Semgrep gate reporting one blocking canary finding and exit code 1](01-semgrep-gate-failure.png)

The gate also passed on [PR #10](https://github.com/ferreldesta/juice-shop-devsecops/actions/runs/50030624727/job/154227136710). The [post-merge master run](https://github.com/ferreldesta/juice-shop-devsecops/actions/runs/50042390624) succeeded, including the SARIF upload.

## 3.3 — Gitleaks finding-based failure

The history scan reported 214 findings and returned exit code 2. The report upload still succeeded. [Failed check in PR #12](https://github.com/ferreldesta/juice-shop-devsecops/actions/runs/50130725790/job/154577023505).

![Gitleaks reporting findings and exit code 2](02-gitleaks-failure.png)

## 3.4 — Trivy filesystem and container image

Both scans were filtered to HIGH and CRITICAL severity and returned exit code 2 when they detected security findings. [Filesystem check](https://github.com/ferreldesta/juice-shop-devsecops/actions/runs/50130725790/job/154577023235).

![Trivy filesystem scan failing with exit code 2](03-trivy-filesystem-failure.png)

The container image build succeeded, and the image scan failed due to security findings. [Container image check](https://github.com/ferreldesta/juice-shop-devsecops/actions/runs/50130725790/job/154577022765).

![Trivy image scan failing with exit code 2](04-trivy-image-failure.png)

## 3.5 — Required status check

The `Project Master` ruleset requires `Semgrep gate`. I reused the harmless canary in [PR #13](https://github.com/ferreldesta/juice-shop-devsecops/pull/13), targeting `master`. GitHub marked the failed check as required and disabled the merge button.

![PR #13 showing a failed required check and disabled merge button](05-required-check-blocks-merge.png)
