# Proof 04 · Protected main branch and CI on every pull request

## What
Nothing reaches `main` without a pull request and green checks.

## How
- Ruleset `protect-main` on the default branch: pull request required, status checks `python` and `terraform` required, force pushes blocked, deletion blocked
- CI workflow: [`.github/workflows/ci.yml`](../../.github/workflows/ci.yml): ruff, pytest (the 14 contracts), terraform fmt and validate. Added in PR #___
- Test: [`tests/test_contracts.py`](../../tests/test_contracts.py)

## Proof
- Ruleset: ![ruleset](img/04-ruleset.png)
- A pull request that went red (terraform fmt), then green after the fix: PR #___ ![checks](img/04-red-green.png)
- Pushing straight to main is refused: ![push refused](img/04-push-refused.png)
