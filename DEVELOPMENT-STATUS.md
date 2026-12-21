# DeFormer Studio — Development Status

**Last updated:** 21 December 2026
**Repository:** https://github.com/blobbyofficial/deformer-studio
**Current app snapshot:** 0.2.8 candidate — full selected-audio path display

## Development rule

Work on one feature at a time. Do not mark a feature complete or move the active focus until its acceptance criteria are implemented and verified. A passing unit test is evidence, not proof of clean-machine, real-checkpoint or physical-GPU integration.

## Current focus: audio import preflight

**Checklist area:** 3 — Audio importing and preflight checks
**Status:** In progress. Corrupt/unsupported/empty-file validation is implemented and passed Windows CI. The current sub-item is displaying the full selected audio path; its Windows Rust tests are awaiting CI verification.

### Already implemented

- Validates that the selected input exists and is non-empty.
- Reads audio metadata and reports duration, sample rate, channel count and frame count before inference.
- Rejects channel layouts the current DeFormer path does not support.
- Warns when mono audio will be duplicated to stereo.
- Calculates the expected number of overlapping four-second model windows before inference.
- Checks available output-drive space and warns when it may be insufficient.
- Emits structured audio-preflight information for the Rust UI.
- Requires a successful preflight for the selected audio path before starting separation.
- Validates standard RIFF/WAV container and chunk lengths to reject truncated WAV files.
- Surfaces corrupt and unsupported audio metadata errors as actionable preflight errors.

### Current change — selected filename and full path

The 0.2.8 candidate adds a wrapped, selectable location line directly below the selected filename. Users can copy its text, and hovering the line reveals the complete path. The rendering helper uses the full path display string instead of shortening it to a basename.

Two Rust unit tests are added:
- Unicode, spaces and punctuation are preserved in the displayed path.
- A path string longer than 260 characters is not shortened.

These tests validate the path text formatter; they do not yet prove that the Windows file picker and filesystem can open every long path. The tests and Windows compilation are wired into GitHub Actions. The checklist requirement remains unchecked until the Windows workflow passes.

### Existing automated evidence

The Python worker regression suite has **24 passing tests**, including:
- Audio metadata, empty-file and unsupported-channel validation.
- Mono-input and low-disk-space warnings.
- Machine-readable preflight output.
- Expected window calculations for short and long audio.
- Sample-rate conversion and duration preservation.
- Truncated RIFF/WAV rejection and unrecognised corrupt audio rejection.
- A regression guard proving truncated WAV rejection occurs before PyTorch import.
- CUDA build validation, explicit CPU-mode consent and monotonic progress reporting.

GitHub Actions run [#48](https://github.com/blobbyofficial/deformer-studio/actions/runs/50788165673) passed all Windows workflow steps for app 0.2.7, including source restoration, patch application, 24 Python tests, Rust release compilation, packaging and artifact upload.

### Still required before audio import/preflight can be marked complete

- [ ] Verify preflight on Windows 11 with a real short WAV file.
- [ ] Verify preflight on Windows 11 with a real FLAC file.
- [ ] Verify mono and stereo source files on Windows.
- [ ] Verify long paths and filenames containing spaces or non-ASCII characters end-to-end, not just in the label formatter.
- [ ] Verify the disk-space warning against a genuinely low-space destination without starting separation.
- [ ] Confirm displayed duration and window count match decoded file metadata.
- [ ] Confirm a valid file proceeds from preflight into real checkpoint inference on the user's RTX 5060.

**Do not start the next feature until the active item and the remaining audio-import acceptance checks are verified.**

## Repository and build status

- [x] Public repository and documentation established.
- [x] Versioned source snapshot and fresh-clone source restoration are in place.
- [x] Windows workflow applies the maintained source overlay before tests and compilation.
- [x] Windows build and packaging passed for app 0.2.7 in run [#48](https://github.com/blobbyofficial/deformer-studio/actions/runs/50788165673).
- [ ] Verify the 0.2.8 selected-path UI and Rust unit tests on Windows.
- [ ] Verify the compiled executable launches on a clean Windows environment.
- [ ] Verify first-run managed-engine setup on Windows.
- [ ] Verify actual CUDA inference with an NVIDIA GPU.

## Checklist accounting

The detailed product checklist contains **438 individual requirements**. The current full-path display requirement remains unchecked until the new Windows tests pass. Remaining requirements stay open until their acceptance criteria are verified.
