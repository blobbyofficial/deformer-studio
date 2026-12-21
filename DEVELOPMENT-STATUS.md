# DeFormer Studio — Development Status

**Last updated:** 21 December 2026
**Repository:** https://github.com/blobbyofficial/deformer-studio
**Current app snapshot:** 0.2.11, merged to `main` in commit `7237e8c`

## Development rule

Work on one feature at a time. Do not mark a feature complete or move the active focus until its acceptance criteria are implemented and verified. A passing unit test is evidence, not proof of clean-machine, real-checkpoint or physical-GPU integration.

## Current focus: audio import preflight

**Checklist area:** 3 — Audio importing and preflight checks
**Status:** In progress. The 0.2.11 drag-and-drop implementation is merged and passed Windows CI, but an actual Windows desktop drag gesture has not yet been exercised. The drag-and-drop checklist item remains open until that interaction is confirmed. Other real-device and end-to-end audio acceptance checks also remain.

### Implemented

- Provides a native **Choose audio…** file-picker button filtered to WAV, FLAC, AIFF/AIF and OGG. It is disabled while the app is busy and clears stale preflight/output state when a new file is selected.
- The merged 0.2.11 code accepts one WAV, FLAC, AIFF or OGG file dropped onto the app window. It shows a drop hint, routes the path through the same selection/preflight reset method as the native picker, and gives explicit feedback for unsupported or multi-file drops.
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

The implementation reads egui's OS-level hovered/dropped file events. It accepts exactly one dropped file with a supported extension, then reuses the same state reset and preflight path as the file picker. A visible hint appears while an external file is dragged over the window. Unsupported extensions and multiple files get explicit messages.

Rust unit tests cover the supported extensions (including uppercase extensions) and reject MP3, M4A, text and extensionless paths. The Windows workflow checks for the drop handler, visible hint, validator and tests.

**The remaining test is interactive:** drag an actual supported audio file onto the running Windows app and confirm the name/path appears and preflight begins. Also confirm unsupported and multi-file drops are rejected. CI builds the code but does not simulate a real OS drag gesture, so the checklist item remains unchecked.

### Automated verification

**26 Python worker tests passed** on Windows, covering input existence/readability, empty/corrupt/truncated files, channel handling, mono warning, disk-space warning, audio planning/resampling, CUDA checks and inference progress.

**6 Rust UI unit tests passed** on Windows:
- Selected path formatting preserves Unicode, spaces and punctuation.
- Selected path formatting does not truncate paths longer than 260 characters.
- The metadata table contains duration, sample rate, channel count and human-readable file size.
- The metadata table retains audio format and preflight estimate rows.
- The drag-and-drop filter accepts WAV, FLAC, AIFF/AIF and OGG extensions case-insensitively.
- The drag-and-drop filter rejects unsupported and extensionless filenames.

GitHub Actions run [#73](https://github.com/blobbyofficial/deformer-studio/actions/runs/50858827425) completed successfully: all 16 workflow steps passed, including source restoration, PowerShell patch application, 26 Python tests, six Rust UI tests, release compilation, Windows ZIP packaging and artifact upload. The generated 0.2.11 Windows artifact was downloaded; both the outer Actions ZIP and inner release ZIP passed integrity checks. The release archive contains `deformer-studio.exe`, `LICENSE`, `README.md` and `THIRD-PARTY-NOTICES.md`.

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
- [x] Windows CI for app 0.2.10 passed all 16 steps in run [#66](https://github.com/blobbyofficial/deformer-studio/actions/runs/50856624098).
- [x] Drag-and-drop implementation merged in commit `7237e8c`; Windows CI passed all 16 steps in run [#73](https://github.com/blobbyofficial/deformer-studio/actions/runs/50858827425).
- [x] Downloaded and inspected the 0.2.11 Windows package; both ZIP layers passed integrity checks and expected contents were verified.
- [ ] Verify the 0.2.11 drag-and-drop interaction on a real Windows desktop.
- [ ] Verify the compiled executable launches on a clean Windows environment.
- [ ] Verify first-run managed-engine setup on Windows.
- [ ] Verify actual CUDA inference with an NVIDIA GPU.

## Checklist accounting

The detailed product checklist contains **438 individual requirements**. **8 are checked**: native audio file picker, input existence/readability validation, corrupt/unsupported audio detection and its corrupt/zero-length input tests, selected filename/full-path display, decoded metadata display, mono-to-stereo explanation, and output disk-space preflight. Drag-and-drop code is merged and CI-tested but remains unchecked pending actual Windows desktop interaction. All remaining requirements stay open until their acceptance criteria are verified.
