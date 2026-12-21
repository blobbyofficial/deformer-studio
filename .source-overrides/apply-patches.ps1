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
