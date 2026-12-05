param(
	[string] $RootDir = (Get-Location).Path,
	[string] $SymbolsDir = $RootDir,
	[string] $NdkBin,
	[switch] $AssumeSameBuild
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Find-LlvmTool([string]$name, [string]$directory)
{
	$fileName = if ($IsWindows) { "$name.exe" } else { $name }
	if ($directory)
	{
		$file = Join-Path $directory $fileName
		if (Test-Path -LiteralPath $file -PathType Leaf) { return $file }
	}

	$tool = Get-Command $fileName -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
	if ($tool) { return $tool.Source }
	throw "Cannot find $fileName. Pass -NdkBin with the Android NDK toolchains/llvm/prebuilt host bin directory."
}

function Find-NdkBin
{
	$ndkRoots = @($env:ANDROID_NDK_ROOT, $env:ANDROID_NDK_HOME, $env:ANDROID_NDK)
	$sdkRoots = @($env:ANDROID_SDK_ROOT, $env:ANDROID_HOME)
	if ($env:LOCALAPPDATA) { $sdkRoots += Join-Path $env:LOCALAPPDATA 'Android/Sdk' }
	foreach ($sdkRoot in $sdkRoots)
	{
		if (!$sdkRoot) { continue }
		$ndkRoots += @(Get-ChildItem -LiteralPath (Join-Path $sdkRoot 'ndk') -Directory -ErrorAction SilentlyContinue |
			Sort-Object LastWriteTime -Descending | Select-Object -ExpandProperty FullName)
	}
	foreach ($ndkRoot in $ndkRoots)
	{
		if (!$ndkRoot) { continue }
		$hostRoot = Join-Path $ndkRoot 'toolchains/llvm/prebuilt'
		$hostToolchain = Get-ChildItem -LiteralPath $hostRoot -Directory -ErrorAction SilentlyContinue | Select-Object -First 1
		if ($hostToolchain) { return (Join-Path $hostToolchain.FullName 'bin') }
	}
}

function Read-Hex([string]$value)
{
	return [UInt64]::Parse($value.Substring(2), [Globalization.NumberStyles]::HexNumber)
}

function Read-Report([string[]]$lines)
{
	$report = @{
		Platform = ''; Architecture = ''; BuildId = ''; LoadBias = $null
		Mappings = [Collections.Generic.List[object]]::new()
		Frames = [Collections.Generic.List[object]]::new()
	}
	$section = ''
	$reportedPc = $null
	foreach ($line in $lines)
	{
		if ($line -match '^\[(?<section>[^\]]+)\]$')
		{
			$section = $Matches.section
			continue
		}
		if ($section -eq 'proc_self_maps')
		{
			if ($line -match '^(?<start>[0-9a-f]+)-(?<end>[0-9a-f]+)\s+\S*x\S*\s+(?<offset>[0-9a-f]+)\s+\S+\s+\S+\s+(?<path>.+)$')
			{
				$report.Mappings.Add(@{
					Start = Read-Hex ('0x' + $Matches.start)
					End = Read-Hex ('0x' + $Matches.end)
					Offset = Read-Hex ('0x' + $Matches.offset)
					Path = $Matches.path -replace ' \(deleted\)$'
				})
			}
			continue
		}
		if ($line -notmatch '^(?<name>[\w]+)=(?<value>.+)$') { continue }
		$name, $value = $Matches.name, $Matches.value
		switch ($name)
		{
			platform { $report.Platform = $value }
			architecture { if ($section -eq 'registers') { $report.Architecture = $value } }
			application_build_id { if ($value -match '^[0-9a-f]+$') { $report.BuildId = $value } }
			application_load_bias { if ($value -match '^0x[0-9a-f]+$') { $report.LoadBias = Read-Hex $value } }
		}
		$isPc = $section -eq 'registers' -and $name -in @('pc', 'rip', 'eip')
		$isFrame = $section -eq 'frame_pointer_backtrace' -and $name -match '^frame_\d+$'
		if ((!$isPc -and !$isFrame) -or $value -notmatch '^0x[0-9a-f]+$') { continue }
		$address = Read-Hex $value
		if ($address -eq 0 -or ($name -eq 'frame_0' -and $reportedPc -eq $address)) { continue }
		if ($isPc) { $reportedPc = $address }
		$report.Frames.Add(@{ Label = $name; Address = $address; IsReturnAddress = $isFrame -and $name -ne 'frame_0' })
	}
	return $report
}

function Read-Elf([string]$readElf, [string]$path)
{
	$listing = @(& $readElf --file-header --notes --program-headers --section-headers --wide $path 2>$null)
	if ($LASTEXITCODE -ne 0) { return }
	$elf = @{
		Path = $path; Machine = ''; BuildId = ''; HasLines = $false
		CodeSegments = [Collections.Generic.List[object]]::new()
	}
	foreach ($line in $listing)
	{
		if ($line -match '^\s*Machine:\s+(?<machine>.+)$') { $elf.Machine = $Matches.machine.Trim() }
		if ($line -match 'Build ID:\s+(?<id>[0-9a-f]+)') { $elf.BuildId = $Matches.id }
		if ($line -match '\]\s+\.(?:z)?debug_line\s+') { $elf.HasLines = $true }
		if ($line -match '^\s*LOAD\s+(?<offset>0x[0-9a-f]+)\s+(?<vaddr>0x[0-9a-f]+)\s+0x[0-9a-f]+\s+(?<size>0x[0-9a-f]+)\s+0x[0-9a-f]+\s+(?<flags>[RWE ]+)\s+0x[0-9a-f]+$')
		{
			if (!$Matches.flags.Contains('E')) { continue }
			$elf.CodeSegments.Add(@{
				Offset = Read-Hex $Matches.offset
				Address = Read-Hex $Matches.vaddr
				Size = Read-Hex $Matches.size
			})
		}
	}
	return $elf
}

function Find-ApplicationSymbols($report, $libraries)
{
	$machine = switch ($report.Architecture)
	{
		arm64 { 'AArch64' }
		arm { 'ARM' }
		x86_64 { 'Advanced Micro Devices X86-64' }
		x86 { 'Intel 80386' }
		default { return }
	}
	if (!$report.BuildId -and !$AssumeSameBuild) { return }

	$matching = @($libraries | Where-Object {
		$_.HasLines -and $_.Machine -eq $machine -and (!$report.BuildId -or $_.BuildId -eq $report.BuildId)
	})
	if ($matching.Count -eq 1) { return $matching[0] }
}

function Get-ElfAddress($report, $elf, $mapping, [UInt64]$address)
{
	if ($null -ne $report.LoadBias)
	{
		if ($address -lt $report.LoadBias) { return }
		$relative = $address - $report.LoadBias
		foreach ($segment in $elf.CodeSegments)
		{
			if ($relative -ge $segment.Address -and ($relative - $segment.Address) -lt $segment.Size) { return $relative }
		}
		return
	}

	$fileOffset = $mapping.Offset + ($address - $mapping.Start)
	foreach ($segment in $elf.CodeSegments)
	{
		if ($fileOffset -ge $segment.Offset -and ($fileOffset - $segment.Offset) -lt $segment.Size)
		{
			return ($segment.Address + ($fileOffset - $segment.Offset))
		}
	}
}

function Read-SourceLocation([string]$symbolizer, $elf, [UInt64]$offset)
{
	$address = '0x{0:x}' -f $offset
	$lines = @(& $symbolizer --output-style=LLVM --functions --inlining --demangle "--obj=$($elf.Path)" $address 2>$null)
	if ($LASTEXITCODE -ne 0) { return }
	for ($index = 0; $index + 1 -lt $lines.Count; $index += 2)
	{
		$location = $lines[$index + 1]
		if ($location -match '^(?<file>.+):(?<line>\d+):\d+(?:\s+.*)?$' -and $Matches.file -ne '??' -and [int]$Matches.line -gt 0)
		{
			return @{ Function = $lines[$index]; Location = $location }
		}
	}
}

function Resolve-Frame($report, $frame, $elf, [string]$symbolizer)
{
	$pc = $frame.Address
	if ($frame.IsReturnAddress -and $report.Architecture -eq 'arm64' -and $pc -ge 4) { $pc -= 4 }
	$mapping = $report.Mappings | Where-Object { $pc -ge $_.Start -and $pc -lt $_.End } | Select-Object -First 1
	$result = [ordered]@{
		Frame = $frame.Label; Address = ('0x{0:x}' -f $frame.Address); Module = ''
		Function = ''; Location = ''; Status = 'No executable mapping'
	}
	if (!$mapping) { return [pscustomobject]$result }

	$result.Module = $mapping.Path
	$result.Status = 'No verified symbols for this module'
	if (!$elf -or [IO.Path]::GetFileName($mapping.Path) -ne 'libApplicationMain.so') { return [pscustomobject]$result }

	$result.Status = 'Program counter outside executable ELF segment'
	$offset = Get-ElfAddress $report $elf $mapping $pc
	if ($null -eq $offset) { return [pscustomobject]$result }

	$result.Status = 'No source line in matching symbols'
	$source = Read-SourceLocation $symbolizer $elf $offset
	if ($source)
	{
		$result.Function = $source.Function
		$result.Location = $source.Location
		$result.Status = 'Resolved'
	}
	return [pscustomobject]$result
}

$reports = @(Get-ChildItem -LiteralPath $RootDir -Filter 'native-crash-*.txt' -File -Recurse)
if ($reports.Count -eq 0) { throw "No native-crash-*.txt found in $RootDir." }
if (!$NdkBin) { $NdkBin = Find-NdkBin }
$readElf = Find-LlvmTool 'llvm-readelf' $NdkBin
$symbolizer = Find-LlvmTool 'llvm-symbolizer' $NdkBin
$libraries = @(Get-ChildItem -LiteralPath $SymbolsDir -Filter 'libApplicationMain.so' -File -Recurse |
	ForEach-Object { Read-Elf $readElf $_.FullName })
if ($libraries.Count -eq 0) { throw "No readable libApplicationMain.so found in $SymbolsDir." }

$reportDirectory = Join-Path $RootDir 'symbolicated_reports'
New-Item -Path $reportDirectory -ItemType Directory -Force | Out-Null
foreach ($file in $reports)
{
	$report = Read-Report (Get-Content -LiteralPath $file.FullName)
	if ($report.Platform -ne 'android') { continue }

	$elf = Find-ApplicationSymbols $report $libraries
	if (!$elf) { Write-Warning "No unique matching libApplicationMain.so with source lines for $($file.Name)." }
	$frames = @(foreach ($frame in $report.Frames) { Resolve-Frame $report $frame $elf $symbolizer })
	$textPath = Join-Path $reportDirectory ("symbolicated_$($file.BaseName).txt")
	$csvPath = Join-Path $reportDirectory ("symbolicated_$($file.BaseName).csv")
	$text = foreach ($frame in $frames)
	{
		if ($frame.Location) { "$($frame.Frame) $($frame.Location) in $($frame.Function)" }
		else { "$($frame.Frame) $($frame.Module) [$($frame.Status)]" }
	}
	Set-Content -LiteralPath $textPath -Value $text -Encoding UTF8
	$frames | Export-Csv -LiteralPath $csvPath -NoTypeInformation -Encoding UTF8
	Write-Host "Wrote $($frames.Count) frames to $textPath"
}
