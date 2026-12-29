# Changelog

Reusable workflows, so a release here is a tag other repositories point at.
Callers pin a tag rather than a branch; see *The moving tag, and how it bites*
in the [README](README.md) for which tag to pin and when it moves.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and the versions follow [Semantic Versioning](https://semver.org/spec/v2.0.0.html)
— where "breaking" means a caller has to change its `with:` block.

## [Unreleased]

### Changed

- `Lint`, this repository's own check, runs only on pull requests to `main`.

## [1.3.0] - 2026-12-22

### Added

- `python-backend.yml`: `timeout-minutes`, `redis-image`, `format-blocking`,
  `mypy-args`, `artifact-path`, `artifact-name`.
- `python-test.yml`: `redis-image`, `uv-version`, `artifact-path`,
  `artifact-name`.
- `python-publish.yml`: `tag-prefix`, `repository-url`.
- `security.yml`: `codeql-queries`, `codeql-timeout-minutes`, `trivy-scanners`,
  `trivy-ignore-unfixed`, `trivy-skip-dirs`, `dependency-review-severity`.
- `dart-package.yml`: `fatal-infos`, `test-args`. `dart-test.yml`: `test-args`.
- `dart-publish.yml`: `release-branch`.
- `flutter-android.yml`: `java-version`, `cache` (off by default, never used
  when signing), `timeout-minutes`, `test-args`, `build-args`, `retention-days`.
- `flutter-web-pages.yml`: `build-args`, `deploy`, `timeout-minutes`.
- A `Lint` workflow for this repository: actionlint, shellcheck, and a check
  that actions are pinned.
- Examples for a pub.dev package and a PyPI release.
- `scripts/android-upload-key.sh`: creates an Android upload keystore with a
  store password and a separate key password typed at a silent prompt, writes
  `key.properties`, and sets the four signing secrets on a GitHub Environment
  for `flutter-android.yml`. It refuses to run when the keystore or
  `key.properties` is not git-ignored, and keeps the old keystore on `--force`.
  Not a workflow, so callers need no change and no tag moves.

### Changed

- Every action is pinned to a commit SHA; CodeQL moves from v3 to v4.
- `python-backend.yml`: `extra-env` can now override the default test variables
  (`DATABASE_URL`, `SECRET_KEY` and so on), which silently won before. Its
  values are no longer expanded by the shell.
- `python-backend.yml`: the pip cache key follows `requirements` under
  `working-directory`.
- `dart-publish.yml`, `flutter-web-pages.yml`: jobs have timeouts, and publish
  and deploy runs queue instead of overlapping.

### Fixed

- `dart-publish.yml`: a `1.2.0-beta` CHANGELOG heading no longer counts as the
  entry for `1.2.0`; a quoted or commented `version:` in `pubspec.yaml` is read
  correctly.
- `flutter-android.yml`: an `api-base` containing `&` or spaces is passed as one
  argument, and `sign: true` without an environment fails before the build.
- `python-publish.yml`: every built wheel is checked against the tag.
- `security.yml`: the SARIF upload is skipped when Trivy wrote no report.
- Examples and header comments pointed at a `v1` tag that does not exist, and
  two example jobs lacked the permissions the called workflow requests.

## [1.2.2] — 2026-12-08

### Fixed

- `python-test.yml`, `python-backend.yml`: `REDIS_URL` is set only when the
  Redis service runs (`redis: true`) and is unset otherwise. It used to point at
  `localhost:6379` even with `redis: false`, so a project that switches to a
  Redis cache when `REDIS_URL` is set failed every test against a Redis that
  was never started. A caller can still set its own `REDIS_URL` through `env`
  (`extra-env` in `python-backend.yml`), which now wins.

## [1.2.1] — 2026-12-08

### Fixed

- `security.yml`: the secret-scan job gets `pull-requests: read`, so
  gitleaks-action can list a pull request's commits instead of failing with 403.
- `python-backend.yml`: installs with `PYO3_USE_ABI3_FORWARD_COMPATIBILITY=1`, so
  a dependency built with PyO3 (e.g. fastuuid) installs on a Python newer than
  PyO3 knows.

## [1.2.0] — 2026-11-23

### Added

- `dart-publish.yml`: publishes a package to pub.dev from a version tag, once
  the tag is on main, matches `pubspec.yaml` and has a CHANGELOG entry. pub.dev
  trusts the run's OIDC token, so no secret is stored.
- `flutter-web-pages.yml`: builds a Flutter app — `example/` by default — for
  the web and deploys it to GitHub Pages, with `base-href` defaulting to the
  repository name.
- `dart-test.yml`: runs a package's tests and nothing else, for a pull request
  gate that should not also format, score or build the example.
- `python-test.yml`: installs a uv-managed Python project and runs its tests,
  with optional Postgres and Redis services and a hook to pin a dependency —
  the matrix lives on the caller's job.
- `python-publish.yml`: builds a Python package and publishes it to PyPI from a
  version tag or release, after checking the tag against the built wheel's
  version. PyPI trusts the run's OIDC token, so no secret is stored.

## [1.1.1] — 2026-09-19

### Fixed

- `dart-package.yml`: install the `webp` tools before pana. pana runs
  `webpinfo`, `cwebp` and `gif2webp` on every `screenshots:` entry, and a
  runner without them lost the 10 "no issues with screenshots" points and
  failed with exit code 127, however sound the images.

## [1.1.0] — 2026-09-17

### Added

- `dart-package.yml`: the gate a published package needs, rather than the app
  checks in `flutter-android.yml`, which build an APK a package does not have.
  Formatting, `--fatal-infos` analysis, tests over both ends of the declared
  constraints, the `example/` that pana never looks at, a CHANGELOG entry for
  the version in `pubspec.yaml`, and the pub.dev score at a zero-point
  threshold. Failed goldens upload as an artifact, because a red golden run
  with nothing to look at tells you nothing you can act on.

### Changed

- The Python and Flutter workflows carry no project-specific defaults any more,
  so the repository could be made public without leaking one project's layout
  into everybody else's pipeline.

## [1.0.0] — 2026-09-08

### Added

- `python-backend.yml`: ruff, mypy, pytest with optional Postgres and Redis
  services, and `pip-audit`.
- `security.yml`: gitleaks over full history, CodeQL, Trivy, and
  dependency-review.
- `flutter-android.yml`: analyze, test, and an APK only when a caller asks for
  one — verifying a branch does not need a build artifact nobody installs.
- An advisory-ignore input, for the case where an advisory has no published fix
  and the alternative is a permanently red pipeline.
- A lint-report mode, so a project can see lint without gating on it while it
  works through the backlog.

### Fixed

- The security gate runs on a private repository without GHAS instead of
  failing on the CodeQL step.
- `permissions:` is spelled literally; GitHub does not evaluate an input there.
- pytest gets the packages the suite actually imports, and no longer has
  `DJANGO_DEBUG` forced on it.
- `trivy-action` is pinned to a tag that exists.
- A green run no longer uploads the failure artifacts that made it look red.
- Dropped the `pub audit` step: pub has no advisory command that exits
  non-zero, so the step could only ever pass.

### Changed

- Moved off the actions still running on Node 20 — `setup-java` v5 and a
  gitleaks release on Node 24.

[1.1.0]: https://github.com/CtrlAltDevelop/ci-workflows/releases/tag/v1.1.0
[1.0.0]: https://github.com/CtrlAltDevelop/ci-workflows/releases/tag/v1.0.0
