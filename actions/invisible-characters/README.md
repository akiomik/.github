# invisible-characters

Fails when a tracked text file holds invisible characters that can hide code from a reader, such as bidirectional controls, zero-width spaces and runs of variation selectors.

```yaml
steps:
  - uses: actions/checkout@v7
  - uses: akiomik/.github/actions/invisible-characters@main
```

- Needs a Linux runner and a checkout. It is one `git grep`, with nothing to install.
- [check.sh](check.sh) holds the rules, and [test.sh](test.sh) an example of each, including what is known to get through.
- It also finds directional marks in Arabic and Hebrew text, and the flags of England, Scotland and Wales, which hide nothing.

## Changing a rule

1. Add the example to `test.sh` and see it fail.
2. Change the rule in `check.sh`, and check it against the repositories that use the action. A mistake stops the CI of all of them.
3. After the merge, repositories without an `actions.lock` run the new rule at once. The others stay on the commit they locked until `gh actions-lock --relock` is run there.
