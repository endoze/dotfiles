# Time to green playbook

Fixes that paid off in this user's repos, grouped by where the minutes go, each with its measured gain and the gotchas found applying it. Tailor each fix to the repo, and pin third-party actions to a SHA with a version comment the way the repo already does.

## Deploy: build the image once, in CI

The biggest single win: gjallarhorn merge-to-live 16.5 to 6 min, f-forge 15-25 to 5.6 min, heimdall's 11 min rebuild removed. The deploy workflow rebuilt an image CI could have built in parallel with the tests.

- A CI `image` job builds the image alongside the tests, runs `docker save`, and uploads the tar with `actions/upload-artifact` (`retention-days: 1`). It runs only on pushes to trunk (`if: github.event_name == 'push'`). The gate job (`all_ci_tests` or similar) needs it and accepts `skipped`, so PRs skip it.
- The deploy keeps its `workflow_run` trigger and gates on `github.event.workflow_run.conclusion == 'success'`. Its publish job needs `permissions: actions: read`, then:

  ```yaml
  - uses: actions/download-artifact@<sha> # vX
    with:
      name: image
      run-id: ${{ github.event.workflow_run.id || github.run_id }}
      github-token: ${{ github.token }}
  - run: docker load -i image.tar
  ```

  then tag `deploy-<env>-<sha>`, push, Helm. Nothing is pushed or tagged before CI is green: a red image in the registry can get pulled and run.
- Small wins in the same jobs: `skip_install: true` on `google-github-actions/setup-gcloud` (25-35s), `cleanup: false` on `docker/setup-buildx-action` (22-39s), `DOCKER_BUILD_RECORD_UPLOAD: "false"`.

Gotchas:
- An image built only on trunk gets its first real build after merge. The user accepts that: "failed deploys are fixable".
- Artifacts expire, so redeploying an old run fails. A manual deploy of a ref from before the change fails too, because the composite action isn't there.
- Watch the deploy by the image tag in the cluster: the deploy can run on a changelog bot's commit while the image carries the merge SHA. A deploy can also report success while its publish job was skipped.

## Docker layer cache

- Split dependency stages from app code: `deps` runs `cargo chef cook`, and `frontend-deps` copies only `package.json`, the lockfile and the workspace file before `pnpm install`.
- Export only those layers. `mode=max` on the final build uploaded per-commit `target/` layers nobody reused (75s, 62-199s of export):

  ```dockerfile
  FROM scratch AS cache
  COPY --from=deps /app/recipe.json /deps
  COPY --from=frontend-deps /app/package.json /frontend-deps
  ```

  Build `--target cache` with `outputs: type=cacheonly` and `cache-to: type=registry,ref=<repo>:buildcache,mode=max`. PRs write `buildcache-pr` and trunk writes `buildcache`. Every build reads both with `cache-from`.
- The final build step needs the same `cache-from`. A `cacheonly` build records cache hits without pulling the layers, so a later step without `cache-from` recompiles every dependency. ratatoskr's image job went from 6-7 to 2 min with this one line. Confirm by finding `cargo chef cook` taking minutes in the image job log.
- Cook with the exact features of the final build (`--features embed-assets`, not `--features pkg/embed-assets`), or the cached dependencies never match.
- Keep the Dockerfile's Rust version in step with CI's toolchain. A dependency that needed newer Rust failed only the image build.
- The first run after restructuring a Dockerfile or bumping the base image has an empty cache. Push twice before reading a number.

## Rust tests and builds

- Use `ubuntu-latest-4-cores` with `timeout-minutes: 30` on the jobs on the critical path (gjallarhorn nextest 627s to 108s with the Postgres changes below, omnius-mc 27 to 14 min cold). heimdall's 8-core runner (`ubuntu-latest-l`) gave 1.4x speed for about 1.5x the cost. Stop there.
- Use `Swatinem/rust-cache` with `save-if: ${{ github.ref == 'refs/heads/master' }}` (or `main`). Each PR had saved its own 1.3 GB cache and evicted trunk's under the 10 GB repo limit. GitHub deletes caches unused for 7 days, so an idle trunk means a cold run (omnius-mc: 27 min).
- sccache in a GCS bucket with keyless auth. "Timed out waiting for server startup" comes from a slow token exchange: rerun, and set `SCCACHE_LOG=debug` if it repeats.
- One compile per job. Several `cargo test` commands with different name filters are several compiles. One `cargo nextest run -E '<filterset>'` replaced three in f-forge (3.9 to 1.6 min). Check that the filter selects the same test counts before and after.
- nextest specifics: run with `--no-fail-fast`. Doctests need a separate `cargo test --doc`. Each test runs in its own process, so global state set by another test (a rustls crypto provider) and in-memory caches don't carry over. That is why caching an expensive hash in memory won't help.
- Lint only what runs: the dev build and the shipped build, plus clippy on the production config inside the job that already builds it. Collapse feature-combination passes (gjallarhorn 5 to 2, lint 2m24s to 1m02s). Skip `--all-features` and `cargo hack --each-feature`. Delete features nothing uses.
- Changing a dependency's features (`dev` turning on `tracing-subscriber/ansi`) rebuilds everything above it. Check with `cargo tree -e features` before splitting a pass by feature.
- Gating code behind a feature can drop its tests from a name-filtered CI pass without anyone noticing. Keep the list in one variable (`DEV_TESTS`).
- Partitioning tests across machines (`nextest --partition`) makes every machine pay the compile. It hasn't paid off yet.
- Drop `apt-get install` steps that nothing needs (no OpenSSL crate in Cargo.lock: 6-10s per job).

## Test time itself

- Sum each test's own time and divide by cores, then compare with wall clock. gjallarhorn showed 1250s of test time in 626s on 2 cores. The cause was sleeps: about 160 `terminate()` calls each waiting a 5s production grace. A test-only setting (`GJH_ENDPOINT_GRACE=0s`) removed about 700s. A few tests keep the real value.
- Test-only knobs keep security settings at production strength: JWKS refresh intervals, PBKDF2 iterations. A committed precomputed hash for setup users keeps the iteration count and skips the per-test cost.
- Use nextest's slow-test output and the runner's per-file timings to find the outliers.

## Postgres in CI

- In a CI-only compose override (`compose.ci.yaml` via `COMPOSE_FILE`, loaded only by the jobs that need it): data on tmpfs, `fsync=off`, `synchronous_commit=off`, `full_page_writes=off`. Use `max_connections=400` when tests use large pools. This helped the Rust repos. It did nothing for c2ai, where the time was in Ruby. Profile SQL time first.
- Keep tests that catch write races free of retries: a retry hides the race.

## Rails (c2ai)

- 4-core runners with 4 `parallel_tests` workers per job (databases `lrtc_test` to `lrtc_test4`). The required check went from 16.4 to 7.5 min.
- Regenerate `spec/parallel_runtime_rspec.log` from CI timings. A month-old log, or one recorded on a Mac, unbalances the groups.
- Make expensive setup specs faster; keep them. Merging three seed spec files into one world load with each case in a rolled-back savepoint took 211s to 69s.
- Larger runners ran Ubuntu 26.04 while `ubuntu-latest` was 24.04. `ruby/setup-ruby` had no prebuilt Ruby for the older patch release (bumped 3.4.8 to 3.4.12). A cached-apt action saved an empty archive and every later run "hit" it. Plain `apt-get install` costs 20-30s and works.

## Frontend

- vitest with jsdom: `pool: 'vmThreads'` with `vmMemoryLimit: '512MB'` on the jsdom project (6.3s to 2.7s). `isolate: false` leaks module state (toast stores, fake timers, `requestAnimationFrame` stubs). Watch for `instanceof` failing across the VM boundary.
- Playwright: run the job in `mcr.microsoft.com/playwright:v<pinned version>-noble` instead of installing browsers from an apt mirror (13 of 15 min at 30 kB/s). The image tag must match the pinned Playwright version.
- Gradle: build cache and parallel builds in `gradle.properties`, and a Makefile mtime check that skips Gradle when nothing changed (26-37s to 10-12s). The configuration cache broke on Skip's Swift task.

## Job graph

- Remove `needs:` edges that only order jobs (omnius-mc's Rust job waited 2.5 min on the frontend job for no reason).
- Sonar runs in its own job that reads coverage artifacts and needs no toolchain. On trunk it runs as a separate workflow after CI so it doesn't gate deploy (c2ai: 3-7.5 min off merge-to-live). Sonar isn't a required check, so it is off the PR critical path.
- With Sonar out of a job, a shallow checkout is enough.
- Check the repo's Actions cache use (`gh cache list`) before adding a cache. c2ai sat at 10.7 GB against a 10 GB limit, so any new cache evicts another.

## Local test runs on macOS

`syspolicyd` and the Falcon sensor scan each new test binary at exec, seconds per binary, before the test's own clock starts, so test timings miss it. gjallarhorn's local `just test` took 19 min for 3.5 min of tests. The fix is launching the terminal multiplexer from an app bundle that holds the Developer Tools exemption (`HerdrServer.app`). Commands run through Claude Code lose the exemption, so measure first-launch times by hand.
