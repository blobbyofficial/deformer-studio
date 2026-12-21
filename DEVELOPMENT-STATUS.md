# DeFormer Studio — Development Status

**Last updated:** 21 December 2026
**Repository:** https://github.com/blobbyofficial/deformer-studio
**Current app snapshot:** 0.2.9 candidate — verified audio metadata display

## Development rule

Work on one feature at a time. Do not mark a feature complete or move the active focus until its acceptance criteria are implemented and verified. A passing unit test is evidence, not proof of clean-machine, real-checkpoint or physical-GPU integration.

## Current focus: audio import preflight

**Checklist area:** 3 — Audio importing and preflight checks
**Status:** In progress. Corrupt/unsupported/empty-file validation and the selected filename/full-path display are implemented. Both changes have passed Windows CI. Real-device and end-to-end audio acceptance checks remain.

### Implemented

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
- Displays the selected audio filename and its full filesystem path below the file picker. The location line wraps, is selectable/copyable, and reveals the full text on hover.

### Current change — decoded audio metadata display

The existing preflight already returns duration, sample rate, channels and file size and displays them in the UI. This 0.2.9 change moves the metadata rows into a single presentation helper and adds focused Rust tests so those four required values cannot silently disappear during future UI edits. The checklist item remains unchecked until the new Windows tests pass.

The two new Rust tests assert duration formatting, the sample rate, channel count, human-readable file size, audio format and the existing preflight estimate rows.

### Existing automated verification

**24 Python worker tests passed** on the Windows GitHub Actions runner, covering audio preflight, corrupt/truncated/empty inputs, sample-rate handling, CUDA checks and inference progress.

**2 Rust UI unit tests passed** on the Windows runner:
- Unicode, spaces and punctuation are preserved in the path display helper.
- A path string longer than 260 characters is not truncated.

GitHub Actions run [#53](https://github.com/blobbyofficial/deformer-studio/actions/runs/50790290585) completed successfully: all 16 workflow steps passed, including source restoration, patch application, Python worker tests, Rust UI tests, release compilation, Windows ZIP packaging and artifact upload. The generated 0.2.8 ZIP was downloaded and its archive integrity and expected executable/licence/documentation contents were checked.

**Scope caveat:** the Rust path tests exercise display formatting. They do not prove that the Windows file picker and filesystem can open every long path. That remains an end-to-end acceptance test.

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
- [x] Windows CI for app 0.2.8 passed all 16 steps in run [#53](https://github.com/blobbyofficial/deformer-studio/actions/runs/50790290585).
- [x] Downloaded and inspected the 0.2.8 Windows package; ZIP integrity and expected contents verified.
- [ ] Verify the compiled executable launches on a clean Windows environment.
- [ ] Verify first-run managed-engine setup on Windows.
- [ ] Verify actual CUDA inference with an NVIDIA GPU.

## Checklist accounting

The detailed product checklist contains **438 individual requirements**. **3 are checked**: corrupt/unsupported audio detection, its corrupt/zero-length input tests, and full selected filename/path display. All remaining requirements stay open until their acceptance criteria are verified.
