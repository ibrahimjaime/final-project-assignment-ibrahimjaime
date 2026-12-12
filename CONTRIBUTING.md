# Contributing

1. Branch from `main`, for example `feat/...` or `fix/...`.
2. Commit as `type(scope): description`, for example
   `feat(data-logger): pin Git revision`.
3. Before a pull request, build the image (`./build.sh`) and check it on the Pi.
4. Update the README if a step, dependency or setting changed.
5. Open a pull request into `main`.

Rules:

- Application code changes go to the
  [app repository](https://github.com/ibrahimjaime/final-project-assignment-apps-ibrahimjaime).
- Keep `SRCREV` pinned to a full commit hash.
- Do not commit machine-specific paths or `poky/build/`.
- Keep all submodules on the same Yocto release.
