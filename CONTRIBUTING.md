# Contributing

`main` is protected: **only the repository owner may push to it directly**. Everyone else works on a
branch and opens a pull request that needs at least one approval.

```sh
git checkout -b feature/your-change
# ... work, commit ...
git push -u origin feature/your-change
gh pr create --fill
```

Read `docs/working-agreement.md` before changing anything. All code is Blood; all money is integer
cents; all rules cite their authoritative source. Never copy code, tests, tables, CSVs or wording from
the reference projects (`ignidash`, `mjcrepeau/retirement-planner`).
