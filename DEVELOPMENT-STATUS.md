# DeFormer Studio — Development Status

**Last updated:** 23 December 2026
**Repository:** https://github.com/blobbyofficial/deformer-studio
**Current main snapshot:** 0.2.15, squash-merged in commit `3473bba`  
**Latest verified Windows build:** Actions run [#91](https://github.com/blobbyofficial/deformer-studio/actions/runs/51290249858) passed all tests and packaging; the post-merge `main` build is running.

## Development rule

Work on one feature at a time. Do not mark a feature complete or move the active focus until its acceptance criteria are implemented and verified. A passing unit test is evidence, not proof of clean-machine, real-checkpoint or physical-GPU integration.

## Current focus: CPU-only inference acceptance (0.2.15)

**Status:** The CPU-only implementation is merged into `main`. Windows CI has successfully restored the source through the PowerShell overlay, passed all 29 Python tests and 20 Rust tests, compiled the release executable and packaged the Windows ZIP. Real-checkpoint CPU inference on a physical Windows machine remains unverified.

### Bug addressed

The previous **Allow slow CPU mode** toggle only permitted CPU fallback when CUDA was unavailable or its self-test failed. It did not force CPU when a CUDA-capable GPU was detected, so the selected mode could still run on the GPU. The UI label and behaviour were misleading.

### Changes in 0.2.15

- Replaces the fallback-permission checkbox with **Use CPU only (bypass NVIDIA GPU)**.
- Passes a dedicated `--cpu-only` argument from Rust to the worker whenever the option is selected.
- Returns the CPU device before calling `torch.cuda.is_available()`, initialising CUDA, or running the GPU self-test in the inference worker.
- Keeps automatic mode separate: it selects CUDA only after the real CUDA self-test succeeds and does not silently fall back to CPU.
- Makes model-stage progress reporting depend on the actual selected device, preventing CUDA event tracking from being created for CPU inference.
- Adds three Rust unit tests and three worker regression tests for CPU selection, CLI forwarding and CPU progress reporting.

### Verification completed so far

- **Windows Actions run #91 passed:** 29 Python tests, 20 Rust tests, source restoration, PowerShell overlay, release compilation and ZIP packaging.
- The Windows artifact was uploaded to the successful Actions run; the post-merge `main` workflow is generating the matching main-branch artifact.
- The old `allow_cpu` worker argument has been removed; CPU mode now passes `--cpu-only` and returns before CUDA availability is queried.
- No claim is made that a real DeFormer checkpoint has completed CPU inference on Windows; that requires an end-to-end run on a Windows machine.

### Manual acceptance still required

- Run a short real audio file with **Use CPU only** selected on a Windows PC that has an NVIDIA GPU; verify the selected-device log reports CPU and the separation completes.
- Verify the same CPU-only selection on a PC where CUDA is unavailable.
- Confirm automatic mode continues to select the GPU after a successful self-test and remains blocked when CUDA is not ready.
- Measure CPU processing time on a representative file and make sure the warning is clear.

## Next feature after CPU-only manual acceptance: audio import preflight

**Checklist area:** 3 — Audio importing and preflight checks
**Status:** In progress. The single-file drag-and-drop implementation and its decision classifier are merged and passed Windows CI. An actual Windows desktop drag gesture still has not been exercised, so the P0 drag-and-drop checklist item remains open. Other real-device and end-to-end audio acceptance checks also remain.

### Implemented

- Provides a native **Choose audio…** file-picker button filtered to WAV, FLAC, AIFF/AIF and OGG. It is disabled while the app is busy and clears stale preflight/output state when a new file is selected.
- Accepts one WAV, FLAC, AIFF or OGG file dropped onto the app window. It shows a drop hint, routes the path through the same selection/preflight reset method as the native picker, and gives explicit feedback for unsupported or multi-file drops.
- Uses a pure drop-event classifier for no event, busy state, multiple files, missing filesystem path, unsupported format and one supported file.
- Clears the previous selected audio, preflight metadata and output directory when a drop is rejected, preventing an earlier track from remaining ready for separation after an unsupported or multi-file drop. Empty events and drops ignored while busy preserve the current selection.
- Uses one shared audio-selection reset for both file-picker and drag-and-drop selection. The reset clears stale completion state, overall progress, per-window progress and progress detail along with old audio metadata/output state, so a newly selected or rejected file cannot display progress from a previous separation.
- Processes queued task-completion events before classifying a dropped file so a previous task that has just finished does not cause an otherwise valid drop to be rejected using stale Busy state.
- Drops received while a task is busy are ignored and logged; multi-file drops are declined because queue importing has not been implemented.
- Validates that the selected input exists and is a regular file before attempting metadata inspection.
- Surfaces audio metadata read failures as actionable preflight errors before inference.
- Rejects empty files, unsupported audio and corrupt metadata before inference starts.
- Validates standard RIFF/WAV container and chunk lengths to reject truncated WAV files.
- Reads and displays duration, audio format/subtype, sample rate, channel count, frame count and source file size.
- Displays the estimated model-window count, estimated output size and available disk space.
- Explains before separation that mono audio will be duplicated to stereo.
- Estimates the total output size for 12 stereo WAV stems, checks free space on the output drive and warns when capacity may be insufficient.
- Disables the Separate audio button and rechecks the disk-space state before starting separation when the estimate does not fit.
- Displays the selected audio filename and its full filesystem path below the file picker. The location line wraps, is selectable/copyable and reveals the full text on hover.
- Emits structured audio-preflight information for the Rust UI and requires a successful preflight for the selected audio path before separation.

### Current acceptance item — drag-and-drop runtime verification

The merged 0.2.11 implementation accepts one supported audio file dropped onto the app window. The 0.2.12 refactor makes every drop outcome explicit and testable, and the UI now uses that classifier. In 0.2.13, rejected drops also clear the previous selected path, preflight result and output directory. Three Rust tests cover rejection messages, no-error outcomes and exactly which drop decisions require the selection reset. In 0.2.14, both replacement selection and rejection use a shared full-state reset; two further tests construct the actual application state and verify that a completed job's selection, preflight, output directory and stale progress are cleared. The successful-path classifier test still uses a Unicode filename with spaces and an uppercase supported extension to check that the path survives unchanged.

The automated tests and Windows build do not simulate an actual OS drag gesture. The P0 checklist item therefore remains unchecked until a supported file is dragged onto the running Windows app, preflight starts and unsupported/multiple-file drops are confirmed in the UI.

### Automated verification

**26 Python worker tests passed** on Windows, covering input existence/readability, empty/corrupt/truncated files, channel handling, mono warning, disk-space warning, audio planning/resampling, CUDA checks and inference progress.

**17 Rust UI unit tests passed** on Windows:
- Selected path formatting preserves Unicode, spaces and punctuation.
- Selected path formatting does not truncate paths longer than 260 characters.
- The metadata table contains duration, sample rate, channel count and human-readable file size.
- The metadata table retains audio format and preflight estimate rows.
- The drag-and-drop filter accepts WAV, FLAC, AIFF/AIF and OGG extensions case-insensitively.
- The drag-and-drop filter rejects unsupported and extensionless filenames.
- Drop classification handles an empty event without action.
- Drop classification ignores an event while the app is busy, before other validation.
- Drop classification rejects multiple files.
- Drop classification reports a dropped item with no filesystem path.
- Drop classification rejects unsupported extensions.
- Drop classification returns a supported Unicode/spaced path unchanged.
- Rejected drops return the appropriate multi-file, missing-path or unsupported-format message.
- Empty, busy and supported drops do not produce rejection errors.
- Only rejected drop decisions request clearing the previous audio selection.

GitHub Actions run [#78](https://github.com/blobbyofficial/deformer-studio/actions/runs/51042120306) completed successfully for 0.2.12: all 17 workflow steps passed, including source restoration, PowerShell patch application, 26 Python tests, 12 Rust UI tests, release compilation, Windows ZIP packaging and artifact upload. The 0.2.13 PR build, [run #82](https://github.com/blobbyofficial/deformer-studio/actions/runs/51048490969), also passed all 17 steps, including 26 Python tests, 15 Rust UI tests, release compilation, Windows ZIP packaging and artifact upload. The 0.2.14 PR build, [run #85](https://github.com/blobbyofficial/deformer-studio/actions/runs/51050521038), passed all 17 steps, including 26 Python tests, 17 Rust UI tests, release compilation, Windows ZIP packaging and artifact upload. The 0.2.14 Windows artifact was downloaded and checked; both the outer Actions ZIP and inner release ZIP passed integrity checks. The package contains `deformer-studio.exe`, `LICENSE`, `README.md` and `THIRD-PARTY-NOTICES.md`.

### Still required before audio import/preflight can be marked complete

- [ ] Exercise drag-and-drop on a running Windows 11 app with a supported file; confirm preflight starts.
- [ ] Confirm unsupported and multiple-file drops show the intended messages in the Windows UI.
- [ ] Verify preflight on Windows 11 with a real short WAV file.
- [ ] Verify preflight on Windows 11 with a real FLAC file.
- [ ] Verify mono and stereo source files on Windows.
- [ ] Verify long paths and filenames containing spaces or non-ASCII characters end-to-end, not just in the label formatter.
- [ ] Verify the disk-space warning against a genuinely low-space destination without starting separation.
- [ ] Confirm displayed duration and window count match decoded file metadata.
- [ ] Confirm a valid file proceeds from preflight into real checkpoint inference on the user's RTX 5060.

**Do not start the next feature until the active drag-and-drop item is manually verified and the remaining audio-import acceptance checks pass or are explicitly recorded as unsupported.**

## Repository and build status

- [x] Public repository and documentation established.
- [x] Versioned source snapshot and fresh-clone source restoration are in place.
- [x] Windows workflow applies the maintained source overlay before tests and compilation.
- [x] Corrupt/truncated audio preflight fix merged in commit `55ddcff`.
- [x] Full selected-audio path display merged in commit `839d4b2`.
- [x] Audio metadata display tests merged in commit `d58ed9b`.
- [x] Input existence/readability tests merged in commit `b03ba59`.
- [x] Native audio file-picker button and supported-format filters confirmed in the Windows-built source.
- [x] Mono-to-stereo preflight explanation confirmed by the worker warning test in Windows run [#57](https://github.com/blobbyofficial/deformer-studio/actions/runs/50854529196).
- [x] Disk-space estimation, low-space warning and separation button gating verified in the Windows-tested worker/UI path.
- [x] Drag-and-drop implementation merged in commit `7237e8c`; Windows CI passed all 16 steps in run [#73](https://github.com/blobbyofficial/deformer-studio/actions/runs/50858827425).
- [x] Drop-event decision classifier and six additional Rust regression tests merged in commit `a9a3527`.
- [x] Rejected-drop stale-selection reset and three Rust regression tests merged in commit `467d19a`.
- [x] Windows CI for app 0.2.13 passed all 17 steps in run [#82](https://github.com/blobbyofficial/deformer-studio/actions/runs/51048490969).
- [x] Downloaded and inspected the 0.2.13 Windows package; both ZIP layers passed integrity checks and expected contents were verified.
- [x] Complete audio-selection and progress reset, plus two application-state regression tests, merged in commit `649f43e`.
- [x] Windows CI for app 0.2.14 passed all 17 steps in run [#85](https://github.com/blobbyofficial/deformer-studio/actions/runs/51050521038).
- [x] Downloaded and inspected the 0.2.14 Windows package; both ZIP layers passed integrity checks and expected contents were verified.
- [x] Windows CI for app 0.2.12 passed all 17 steps in run [#78](https://github.com/blobbyofficial/deformer-studio/actions/runs/51042120306).
- [x] Downloaded and inspected the 0.2.12 Windows package; both ZIP layers passed integrity checks and expected contents were verified.
- [ ] Verify the 0.2.13 drag-and-drop interaction on a real Windows desktop.
- [ ] Verify the compiled executable launches on a clean Windows environment.
- [ ] Verify first-run managed-engine setup on Windows.
- [ ] Verify actual CUDA inference with an NVIDIA GPU.

## Checklist accounting

The detailed product checklist contains **439 individual requirements**. **8 are checked**: native audio file picker, input existence/readability validation, corrupt/unsupported audio detection and its corrupt/zero-length input tests, selected filename/full-path display, decoded metadata display, mono-to-stereo explanation, and output disk-space preflight. Drag-and-drop code and decision handling are merged and CI-tested but remain unchecked pending actual Windows desktop interaction. All remaining requirements stay open until their acceptance criteria are verified. The new CPU-only mode requirement remains unchecked until Windows CI and the manual acceptance checks above are complete.
