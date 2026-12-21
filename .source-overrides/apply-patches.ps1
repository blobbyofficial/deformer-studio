$ErrorActionPreference = 'Stop'

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$workerPath = Join-Path $repoRoot 'worker.py'
$testPath = Join-Path $repoRoot 'tests\test_audio_preflight.py'
$newline = [string][char]10
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

if (!(Test-Path -LiteralPath $workerPath)) {
    throw "The restored worker.py file is missing."
}
if (!(Test-Path -LiteralPath $testPath)) {
    throw "The restored audio preflight test file is missing."
}

$worker = [System.IO.File]::ReadAllText($workerPath)
$worker = $worker.Replace(([string][char]13 + [string][char]10), $newline)

if (!$worker.Contains('def _validate_riff_wave_container(')) {
    $helper = @'
def _validate_riff_wave_container(input_path: Path, file_size: int) -> None:
    """Reject WAV files whose RIFF/container chunks extend beyond the actual file.

    libsndfile can expose a shortened frame count for a PCM WAV whose data was
    truncated after its header was written. Checking the RIFF declaration keeps
    preflight from treating that damaged file as a valid, shorter recording.
    Other containers (including RF64) are validated by the audio decoder.
    """
    try:
        with input_path.open("rb") as source:
            header = source.read(12)
            if len(header) < 12 or header[:4] != b"RIFF" or header[8:12] != b"WAVE":
                return

            declared_riff_size = int.from_bytes(header[4:8], byteorder="little", signed=False)
            if declared_riff_size == 0xFFFFFFFF:  # RF64-style sentinel; use libsndfile validation.
                return

            declared_file_size = declared_riff_size + 8
            if declared_file_size > file_size:
                raise ValueError(
                    "The WAV file appears truncated: its RIFF header declares "
                    f"{declared_file_size:,} bytes, but only {file_size:,} bytes are present."
                )
            if declared_file_size < 12:
                raise ValueError("The WAV file has an invalid RIFF container length.")

            offset = 12
            has_data_chunk = False
            while offset + 8 <= declared_file_size:
                source.seek(offset)
                chunk_header = source.read(8)
                if len(chunk_header) != 8:
                    raise ValueError("The WAV file is truncated inside a chunk header.")

                chunk_id = chunk_header[:4]
                chunk_size = int.from_bytes(chunk_header[4:8], byteorder="little", signed=False)
                chunk_start = offset + 8
                chunk_end = chunk_start + chunk_size
                if chunk_end > declared_file_size or chunk_end > file_size:
                    label = chunk_id.decode("ascii", errors="replace").strip() or "unknown"
                    raise ValueError(
                        f"The WAV file appears truncated: its {label!r} chunk declares "
                        f"{chunk_size:,} data bytes beyond the available file contents."
                    )

                if chunk_id == b"data":
                    has_data_chunk = True

                next_offset = chunk_end + (chunk_size & 1)
                if next_offset > declared_file_size or next_offset > file_size:
                    raise ValueError("The WAV file is truncated before the end of a padded chunk.")
                offset = next_offset

            if not has_data_chunk:
                raise ValueError("The WAV file does not contain a valid audio data chunk.")
    except OSError as error:
        raise ValueError(f"Could not validate the WAV container: {error}") from error


'@
    $helper = $helper.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10) + $newline + $newline
    $signature = 'def inspect_audio_file(input_path: Path, output_dir: Path | None = None) -> dict:' + $newline
    if (!$worker.Contains($signature)) {
        throw "Could not find the audio preflight insertion point in worker.py."
    }
    $worker = $worker.Replace($signature, $helper + $signature)
}

$preflightCall = '_validate_riff_wave_container(input_path, int(stat.st_size))'
if (!$worker.Contains($preflightCall)) {
    $oldStatBlock = @'
    stat = input_path.stat()
    if stat.st_size <= 0:
        raise ValueError("The selected audio file is empty.")

    try:
'@
    $newStatBlock = @'
    stat = input_path.stat()
    if stat.st_size <= 0:
        raise ValueError("The selected audio file is empty.")

    _validate_riff_wave_container(input_path, int(stat.st_size))

    try:
'@
    $oldStatBlock = $oldStatBlock.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10)
    $newStatBlock = $newStatBlock.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10)
    if (!$worker.Contains($oldStatBlock)) {
        throw "Could not find the audio preflight validation block in worker.py."
    }
    $worker = $worker.Replace($oldStatBlock, $newStatBlock)
}

[System.IO.File]::WriteAllText($workerPath, $worker, $utf8NoBom)

$tests = [System.IO.File]::ReadAllText($testPath)
$tests = $tests.Replace(([string][char]13 + [string][char]10), $newline)
if (!$tests.Contains('import builtins' + $newline)) {
    $importAnchor = 'import contextlib' + $newline
    if (!$tests.Contains($importAnchor)) {
        throw "Could not find the audio test import section."
    }
    $tests = $tests.Replace($importAnchor, 'import builtins' + $newline + $importAnchor)
}

if (!$tests.Contains('def test_truncated_wav_is_rejected_before_inference_imports(')) {
    $newTests = @'
    def test_truncated_wav_is_rejected_before_inference_imports(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            audio = root / "truncated.wav"
            self._write_audio(audio, seconds=1.0)
            original = audio.read_bytes()
            audio.write_bytes(original[:-2])

            original_import = builtins.__import__

            def reject_torch_import(name, *args, **kwargs):
                if name == "torch" or name.startswith("torch."):
                    raise AssertionError("Audio preflight must not import PyTorch or start inference.")
                return original_import(name, *args, **kwargs)

            with patch("builtins.__import__", side_effect=reject_torch_import):
                with self.assertRaisesRegex(ValueError, "appears truncated"):
                    worker.inspect_audio_file(audio, root)

    def test_unrecognised_corrupt_audio_has_actionable_error(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            audio = root / "corrupt.wav"
            audio.write_bytes(b"not an audio container" * 8)

            with self.assertRaisesRegex(ValueError, "corrupt or use an unsupported codec"):
                worker.inspect_audio_file(audio, root)

'@
    $newTests = $newTests.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10) + $newline + $newline
    $testAnchor = '    def test_empty_file_is_rejected(self) -> None:' + $newline
    if (!$tests.Contains($testAnchor)) {
        throw "Could not find the audio preflight test insertion point."
    }
    $tests = $tests.Replace($testAnchor, $newTests + $testAnchor)
}

[System.IO.File]::WriteAllText($testPath, $tests, $utf8NoBom)
Write-Output "Applied the WAV integrity preflight patch."


# Keep the selected source path visible in the app, not just its basename.
$mainPath = Join-Path $repoRoot 'src\main.rs'
if (!(Test-Path -LiteralPath $mainPath)) {
    throw "The restored Rust application source is missing."
}
$main = [System.IO.File]::ReadAllText($mainPath)
$main = $main.Replace(([string][char]13 + [string][char]10), $newline)

if (!$main.Contains('fn audio_path_display(path: &Path) -> String {')) {
    $oldSelection = @'
                    match &self.selected_audio {
                        Some(path) => ui.label(path.file_name().and_then(|s| s.to_str()).unwrap_or("Selected audio")),
                        None => ui.label(egui::RichText::new("No audio selected").color(egui::Color32::GRAY)),
                    };
                });
'@
    $newSelection = @'
                    match &self.selected_audio {
                        Some(path) => ui.label(path.file_name().and_then(|s| s.to_str()).unwrap_or("Selected audio")),
                        None => ui.label(egui::RichText::new("No audio selected").color(egui::Color32::GRAY)),
                    };
                });
                if let Some(path) = &self.selected_audio {
                    let full_path = audio_path_display(path);
                    ui.add(
                        egui::Label::new(
                            egui::RichText::new(format!("Location: {full_path}"))
                                .small()
                                .color(egui::Color32::GRAY),
                        )
                        .wrap()
                        .selectable(true),
                    )
                    .on_hover_text(&full_path);
                }
'@
    $oldSelection = $oldSelection.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10)
    $newSelection = $newSelection.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10)
    if (!$main.Contains($oldSelection)) {
        throw "Could not find the selected-audio UI block in src/main.rs."
    }
    $main = $main.Replace($oldSelection, $newSelection)

    $helper = @'
fn audio_path_display(path: &Path) -> String {
    // PathBuf keeps the operating-system path intact; convert only for display.
    // This preserves ordinary Unicode names and does not shorten long paths.
    path.to_string_lossy().into_owned()
}

#[cfg(test)]
mod audio_path_display_tests {
    use super::{audio_path_display, PathBuf};

    #[test]
    fn audio_path_display_preserves_unicode_spaces_and_punctuation() {
        let original = r"C:\Audio Imports\東京 - café\mix #2.wav";
        assert_eq!(audio_path_display(&PathBuf::from(original)), original);
    }

    #[test]
    fn audio_path_display_does_not_truncate_long_paths() {
        let mut path = PathBuf::from(r"C:\Audio Imports");
        for index in 0..8 {
            path.push(format!("long directory {index:02} {}", "x".repeat(30)));
        }
        path.push("very long mixdown.wav");

        let displayed = audio_path_display(&path);
        assert!(displayed.len() > 260, "expected a path longer than MAX_PATH");
        assert!(displayed.ends_with("very long mixdown.wav"));
    }
}

'@
    $helper = $helper.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10) + $newline + $newline
    $mainAnchor = 'fn main() -> eframe::Result<()> {' + $newline
    if (!$main.Contains($mainAnchor)) {
        throw "Could not find the Rust main() insertion point."
    }
    $main = $main.Replace($mainAnchor, $helper + $mainAnchor)
}

[System.IO.File]::WriteAllText($mainPath, $main, $utf8NoBom)
Write-Output "Applied the full audio-path display patch."
