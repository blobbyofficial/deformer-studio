# DeFormer Studio — Development Status

**Last updated:** 21 December 2026
**Repository:** https://github.com/blobbyofficial/deformer-studio
**Current app snapshot:** 0.2.10 candidate — explicit missing/unreadable audio input tests

## Development rule

Work on one feature at a time. Do not mark a feature complete or move the active focus until its acceptance criteria are implemented and verified. A passing unit test is evidence, not proof of clean-machine, real-checkpoint or physical-GPU integration.

## Current focus: audio import preflight

**Checklist area:** 3 — Audio importing and preflight checks
**Status:** In progress. The next sub-item is confirming that missing and unreadable input files are rejected with actionable errors before inference. The worker already has the guards; this 0.2.10 change adds explicit regression coverage. The checklist item remains unchecked until Windows CI passes.

### Implemented

- Validates that the selected input exists and is non-empty.
- Reads audio metadata and reports duration, sample rate, channel count, frame count and source file size before inference.
- Displays duration, audio format/subtype, sample rate, channels and file size in the preflight table.
- Displays the estimated model-window count, estimated output size and available disk space.
- Rejects channel layouts the current DeFormer path does not support.
- Explains before separation that mono audio will be duplicated to stereo; the warning appears in the preflight UI and is logged again when the worker begins decoding.
- Calculates the expected number of overlapping four-second model windows before inference.
- Estimates the total output size for 12 stereo WAV stems, checks free space on the output drive, and warns when capacity may be insufficient.
- Disables the Separate audio button and rechecks the disk-space state before starting separation when the estimate does not fit.
- Emits structured audio-preflight information for the Rust UI.
- Requires a successful preflight for the selected audio path before starting separation.
- Validates standard RIFF/WAV container and chunk lengths to reject truncated WAV files.
- Surfaces corrupt and unsupported audio metadata errors as actionable preflight errors.
- Displays the selected audio filename and its full filesystem path below the file picker. The location line wraps, is selectable/copyable, and reveals the full text on hover.

### Current change — input existence and readability

The inference worker rejects a path that is not a file before attempting metadata inspection. For files that exist but cannot be opened, it wraps the decoder/metadata exception in an actionable preflight error. This 0.2.10 change adds dedicated tests for both cases and requires Windows CI to find those tests before running the suite.

The two tests cover a missing path and a valid-looking WAV file whose metadata reader raises `PermissionError`. The checklist requirement remains unchecked until both pass on Windows.

### Existing automated verification

**24 Python worker tests passed** on the Windows GitHub Actions runner, covering audio preflight, corrupt/truncated/empty inputs, sample-rate handling, CUDA checks and inference progress. The mono-input test explicitly verifies that the preflight warning says its channel will be duplicated to stereo. The low-disk-space test forces a 100-byte free-space result and confirms that preflight returns `disk_space_ok = false` with a warning.

**4 Rust UI unit tests passed** on Windows:
- Unicode, spaces and punctuation are preserved in the selected path display helper.
- Path display does not truncate path strings longer than 260 characters.
- Duration, sample rate, channel count and human-readable source file size are present in the audio metadata table.
- Audio format and preflight estimate rows remain present alongside the required metadata.

GitHub Actions run [#57](https://github.com/blobbyofficial/deformer-studio/actions/runs/50854529196) completed successfully: all 16 workflow steps passed, including source restoration, patch application, 24 Python worker tests, four Rust UI tests, release compilation, Windows ZIP packaging and artifact upload. The generated 0.2.9 package was downloaded and both the artifact wrapper and inner Windows ZIP passed integrity checks; the inner archive contains the executable, licence, README and third-party notices.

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
- [x] Mono-to-stereo preflight explanation confirmed by the worker warning test in Windows run [#57](https://github.com/blobbyofficial/deformer-studio/actions/runs/50854529196).
- [x] Disk-space estimation, low-space warning and separation button gating verified in the Windows-tested worker/UI path.
- [x] Windows CI for app 0.2.9 passed all 16 steps in run [#57](https://github.com/blobbyofficial/deformer-studio/actions/runs/50854529196).
- [x] Downloaded and inspected the 0.2.9 Windows package; both ZIP layers passed integrity checks and expected contents were verified.
- [ ] Verify the compiled executable launches on a clean Windows environment.
- [ ] Verify first-run managed-engine setup on Windows.
- [ ] Verify actual CUDA inference with an NVIDIA GPU.

## Checklist accounting

The detailed product checklist contains **438 individual requirements**. **6 are checked**: corrupt/unsupported audio detection, its corrupt/zero-length input tests, full selected filename/path display, duration/sample-rate/channel-count/file-size display, the mono-to-stereo explanation, and the preflight disk-space check. All remaining requirements stay open until their acceptance criteria are verified.
