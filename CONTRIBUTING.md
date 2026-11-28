# Contributing

Thanks for helping. Keep changes small and tested.

1. Dart packages live in `packages/`. Run `dart pub get`, `dart analyze` and `dart test` in the package you touch.
2. The file formats are defined twice on purpose (Dart and the Python reference in `tool/`). A format change
   needs both implementations and regenerated golden files: `python tool/gen_golden.py`.
3. No rules are re-implemented here. Validation uses the official artefacts; do not paste rule text into the code.
4. Be honest in docs: say what is verified and how (see `docs/VERIFICATION_STATUS.md`).
5. By contributing you agree your contribution is licensed under Apache-2.0.
