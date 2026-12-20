# DeFormer Studio — Development Status

**Last updated:** 20 December 2026  
**Repository:** https://github.com/blobbyofficial/deformer-studio  
**Current app snapshot:** 0.2.6

## Development rule

Work on one feature at a time. Do not mark a feature complete or move the active focus until its acceptance criteria are implemented and verified. A passing unit test is evidence, not proof of Windows, GPU or real-checkpoint integration.

## Current focus: audio import preflight

**Checklist area:** 3 — Audio importing and preflight checks  
**Status:** In progress — automated checks pass; Windows integration is still outstanding.

Implemented in the inference worker:

- Validates that the selected input exists and is non-empty.
- Reads audio metadata and reports duration, sample rate, channel count and frame count before inference.
- Rejects channel layouts the current DeFormer path does not support.
- Warns when mono input will be duplicated to stereo.
- Calculates the expected number of overlapping four-second model windows before loading the model.
- Checks output-disk capacity and reports low-space warnings before separation.
- Emits a structured preflight event that the desktop app can consume.

### Automated verification

The current Python regression suite has **22 passing tests**:

- Audio metadata, empty-file and unsupported-channel validation.
- Mono-input warning behaviour.
- Low-disk-space warning behaviour.
- Machine-readable preflight event output.
- 10-second audio planning to four windows, including 48 kHz input.
- 340-second audio planning to 169 windows.
- Sample-rate conversion and duration preservation.
- CUDA-build detection, runtime-version validation and explicit CPU-mode consent.
- Monotonic model-stage progress reporting.

Run locally after restoring the source files:

```powershell
.\restore-source.bat
python -m unittest discover -s tests -v
```

### Still required before this feature can be marked complete

- [ ] Verify preflight on Windows 11 with a real short WAV file.
- [ ] Verify preflight on Windows 11 with a real FLAC file.
- [ ] Verify mono and stereo source files on Windows.
- [ ] Verify long paths and filenames containing spaces or non-ASCII characters.
- [ ] Verify corrupt/truncated audio fails before model loading and produces a useful message.
- [ ] Verify the disk-space warning against a genuinely low-space destination without starting a separation.
- [ ] Confirm the displayed decoded duration and window count match the actual file metadata.
- [ ] Confirm a valid file proceeds from preflight into real checkpoint inference on the user's RTX 5060.

**Do not start the next feature until these checks pass or are explicitly recorded as unsupported.**

## Repository and build status

- [x] Public GitHub repository created and populated with project documentation, licence and feature checklist.
- [x] Versioned source snapshot committed; its Git object hash was verified against the local archive.
- [x] Fresh-clone source restoration added.
- [x] Windows build workflow restores source and runs Python regression tests before compiling.
- [ ] Confirm the latest GitHub Actions Windows build succeeds.
- [ ] Verify the compiled Windows executable launches on a clean Windows environment.
- [ ] Verify a first-run managed-engine setup on Windows.
- [ ] Verify actual CUDA inference with an NVIDIA GPU.

## Checklist accounting

The detailed product checklist currently contains **438 individual requirements**. They remain unchecked until each requirement has been verified against its acceptance criteria. The status above records test evidence separately and does not silently mark broader requirements as complete.
