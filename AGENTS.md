# Working on Puma

Read [docs/folder-structure.md](docs/folder-structure.md) before adding a file, and [docs/native-conventions.md](docs/native-conventions.md) before writing Swift.

- This repository is public. No names, addresses, hosts, home folders, keys, pictures or words of a real person or a real meeting, in code, tests, commits or pull requests. Invent the examples. The author of a commit is the exception. `make lint` finds the common forms, not all of them.
- One thing has one place. Look for the component, model or rule before writing one. Repeated code fails `make lint`.
- Behaviour is described in `docs/features/`. Change the feature file in the same commit as the behaviour.
- A rule that a machine can check gets a linter, with a form it finds and a form it lets through.
- Run `make check` before you push. After a change to the interface also run `make walk` and look at the pictures in `build/walk/`. `make pictures` does the same and renews the README's.
- `make walk` shows nothing on the screen. Never test with windows, sound or keys that reach the person at the Mac.
- A new page, or a new state of one, goes into `Place` in `ButtonTests`: the test presses every button there. Nothing a person can press may stop the app.
