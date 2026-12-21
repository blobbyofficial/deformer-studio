# DeFormer Studio — Development Status

**Last updated:** 21 December 2026
**Repository:** https://github.com/blobbyofficial/deformer-studio
**Current app snapshot:** 0.2.11 candidate — single-file audio drag-and-drop import

## Development rule

Work on one feature at a time. Do not mark a feature complete or move the active focus until its acceptance criteria are implemented and verified. A passing unit test is evidence, not proof of clean-machine, real-checkpoint or physical-GPU integration.

## Current focus: audio import preflight

**Checklist area:** 3 — Audio importing and preflight checks
**Status:** In progress. The 0.2.11 candidate adds single-file drag-and-drop import for the same supported formats as the native picker. Its Windows regression tests and release build are awaiting CI verification. Other completed preflight items and real-device acceptance checks remain as recorded below.

### Implemented

- Provides a native **Choose audio…** file-picker button filtered to WAV, FLAC, AIFF/AIF and OGG. It is disabled while the app is busy and clears stale preflight/output state when a new file is selected.
- The 0.2.11 candidate accepts one WAV, FLAC, AIFF or OGG file dropped anywhere over the app window. It shows a drop hint, uses the same selection/preflight path as the native picker, and gives explicit feedback for unsupported, multi-file or busy-state drops.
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
- Emits structured audio-preflight information for the Rust UI.
- Requires a successful preflight for the selected audio path before starting separation.

### Current change — audio drag-and-drop

The 0.2.11 candidate reads the OS-level dropped-file event from egui, accepts one path with a supported audio extension, and sends it through the same selection method as the native file picker. This clears the old preflight and output state before starting a new preflight. While a file is dragged over the window, the audio panel shows a visible drop hint. Multiple-file drops are explicitly declined because the queue/multi-file import feature is not implemented; unsupported file extensions get a format-specific message. Drops received while the app is busy are ignored and logged.

Two Rust tests cover the supported extensions (including uppercase extensions) and reject MP3/M4A/text/no-extension paths. The Windows workflow asserts that the handler, drop hint, validator and tests exist. The checklist item remains unchecked until CI passes.

### Existing automated verification

**26 Python worker tests passed** on the Windows GitHub Actions runner. These include dedicated regressions for:
- A missing audio path being rejected before metadata inspection.
- An existing WAV file whose metadata reader raises `PermissionError` being surfaced as an actionable read error.
- Empty, corrupt and truncated WAV inputs.
- Unsupported channel layouts and mono-input duplication warnings.
- Low-disk-space warning state.
- Audio duration/window planning and sample-rate conversion.
- CUDA/runtime checks and inference progress reporting.

**4 Rust UI unit tests passed** on Windows:
- Unicode, spaces and punctuation are preserved in the selected path display helper.
- Path display does not truncate path strings longer than 260 characters.
- Duration, sample rate, channel count and human-readable source file size are present in the audio metadata table.
- Audio format and preflight estimate rows remain present alongside the required metadata.

GitHub Actions run [#66](https://github.com/blobbyofficial/deformer-studio/actions/runs/50856624098) completed successfully: all 16 workflow steps passed, including source restoration, patch application, 26 Python worker tests, four Rust UI tests, release compilation, Windows ZIP packaging and artifact upload. The generated 0.2.10 package was downloaded and verified; the outer artifact and inner Windows ZIP passed integrity checks, and the inner archive contains the executable, licence, README and third-party notices.

**Correction recorded:** the first 0.2.10 CI attempt (#65) caught a missing closing quote in the package version string. That was fixed in commit `821f09b`; the corrected head passed run #66. The failed attempt was not counted as verification.

### Still required before audio import/preflight can be marked complete

- [ ] Verify preflight on Windows 11 with a real short WAV file.
- [ ] Verify preflight on Windows 11 with a real FLAC file.
- [ ] Verify mono and stereo source files on Windows.
- [ ] Verify long paths and filenames containing spaces or non-ASCII characters end-to-end, not just in the label formatter.
- [ ] Verify the disk-space warning against a genuinely low-space destination without starting separation.
- [ ] Confirm displayed duration and window count match decoded file metadata.
- [ ] Confirm a valid file proceeds from preflight into real checkpoint inference on the user's RTX 5060.

**Do not start the next feature until the remaining audio-import acceptance checks pass or are explicitly recorded as unsupported.**

## Repository and build status

- [x] Public repository and documentation established.
- [x] Versioned source snapshot and fresh-clone source restoration are in place.
- [x] Windows workflow applies the maintained source overlay before tests and compilation.
- [x] Corrupt/truncated audio preflight fix merged in commit `55ddcff`.
- [x] Full selected-audio path display merged in commit `839d4b2`.
- [x] Audio metadata display tests merged in commit `d58ed9b`.
- [x] Input existence/readability tests merged in commit `b03ba59`.
- [x] Native audio file-picker button and supported-format filters confirmed in the Windows-built source snapshot.
- [x] Mono-to-stereo preflight explanation confirmed by the worker warning test in Windows run [#57](https://github.com/blobbyofficial/deformer-studio/actions/runs/50854529196).
- [x] Disk-space estimation, low-space warning and separation button gating verified in the Windows-tested worker/UI path.
- [x] Windows CI for app 0.2.10 passed all 16 steps in run [#66](https://github.com/blobbyofficial/deformer-studio/actions/runs/50856624098).
- [x] Downloaded and inspected the 0.2.10 Windows package; both ZIP layers passed integrity checks and expected contents were verified.
- [ ] Verify the compiled executable launches on a clean Windows environment.
- [ ] Verify first-run managed-engine setup on Windows.
- [ ] Verify actual CUDA inference with an NVIDIA GPU.

## Checklist accounting

The detailed product checklist contains **438 individual requirements**. **8 are checked**: native audio file picker, input existence/readability validation, corrupt/unsupported audio detection and corrupt/zero-length input tests, selected filename/full-path display, decoded metadata display, mono-to-stereo explanation, and output disk-space preflight. All remaining requirements stay open until their acceptance criteria are verified.
