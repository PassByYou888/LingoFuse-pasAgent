# =============================================================================
# build_llm_service.ps1
# -----------------------------------------------------------------------------
# Use PyInstaller to compile four Python scripts into standalone Windows
# executables:
#
#   1. llm_service.py     ->  llm_service.exe
#        Local LLM inference service (llama.cpp / transformers backend)
#
#   2. llm_proxy.py       ->  llm_proxy.exe
#        Pure-text forwarder to an OpenAI-compatible backend
#        (LM Studio / Ollama / vLLM / cloud APIs)
#
#   3. llm_proxy_tool.py  ->  llm_proxy_tool.exe
#        Forwarder with server-side MCP tool execution via
#        language_middleware (LingoFuse LLM Tool Bridge, LTB)
#
#   4. llm_test.py        ->  llm_test.exe
#        Interactive multi-session test client
#
# Prerequisites:
#   - Python 3.8+ (3.10 ~ 3.12 recommended)
#   - PyInstaller installed: pip install pyinstaller
#   - Runtime dependencies installed: pip install -r requirements.txt
#   - Source files located in the current directory (or pass -SourceDir)
#
# Usage (run from the src directory that contains the .py files):
#   powershell -ExecutionPolicy Bypass -File .\build_llm_service.ps1
#
# Optional parameters:
#   -SourceDir <path>   Directory containing the four .py source files.
#                       Default: the script's own directory.
#   -OutputDir <path>   Directory for the produced EXEs.
#                       Default: <SourceDir>\dist
#   -BuildDir  <path>   PyInstaller work directory.
#                       Default: <SourceDir>\build
#   -SkipService        Skip building llm_service.exe
#   -SkipProxy          Skip building llm_proxy.exe
#   -SkipProxyTool      Skip building llm_proxy_tool.exe
#   -SkipTest           Skip building llm_test.exe
#
# Output (default):
#   .\dist\llm_service.exe
#   .\dist\llm_proxy.exe
#   .\dist\llm_proxy_tool.exe
#   .\dist\llm_test.exe
#
# =============================================================================

[CmdletBinding()]
param(
    [string]$SourceDir,
    [string]$OutputDir,
    [string]$BuildDir,
    [switch]$SkipService,
    [switch]$SkipProxy,
    [switch]$SkipProxyTool,
    [switch]$SkipTest
)

$ErrorActionPreference = "Stop"

# ---------------------------------------------------------------------------
# Resolve directories
# ---------------------------------------------------------------------------
if (-not $SourceDir -or $SourceDir.Trim() -eq "") {
    if ($PSScriptRoot -and $PSScriptRoot.Trim() -ne "") {
        $SourceDir = $PSScriptRoot
    } else {
        $SourceDir = (Get-Location).Path
    }
}
$SourceDir = (Resolve-Path -LiteralPath $SourceDir).Path

if (-not $OutputDir -or $OutputDir.Trim() -eq "") {
    $OutputDir = Join-Path $SourceDir "dist"
}
if (-not $BuildDir -or $BuildDir.Trim() -eq "") {
    $BuildDir = Join-Path $SourceDir "build"
}

# ---------------------------------------------------------------------------
# Source file paths
# ---------------------------------------------------------------------------
$ServiceScript   = Join-Path $SourceDir "llm_service.py"
$ProxyScript     = Join-Path $SourceDir "llm_proxy.py"
$ProxyToolScript = Join-Path $SourceDir "llm_proxy_tool.py"
$TestScript      = Join-Path $SourceDir "llm_test.py"

# Spec file names (PyInstaller writes them next to the CWD)
$SpecFiles = @(
    "llm_service.spec",
    "llm_proxy.spec",
    "llm_proxy_tool.spec",
    "llm_test.spec"
)

# ---------------------------------------------------------------------------
# Banner
# ---------------------------------------------------------------------------
Write-Host ""
Write-Host "===========================================================" -ForegroundColor Cyan
Write-Host " LingoFuse LLM Toolchain Build Script" -ForegroundColor Cyan
Write-Host "===========================================================" -ForegroundColor Cyan
Write-Host "  Source directory : $SourceDir" -ForegroundColor Gray
Write-Host "  Output directory : $OutputDir" -ForegroundColor Gray
Write-Host "  Build  directory : $BuildDir" -ForegroundColor Gray
Write-Host ""

# ---------------------------------------------------------------------------
# Pre-flight checks
# ---------------------------------------------------------------------------
Write-Host "[Check] PyInstaller ..." -ForegroundColor Yellow
try {
    $pyiVersion = (pyinstaller --version) 2>&1
    Write-Host "  PyInstaller version: $pyiVersion" -ForegroundColor Green
} catch {
    Write-Host "  [ERROR] PyInstaller is not installed. Please run:" -ForegroundColor Red
    Write-Host "          pip install pyinstaller" -ForegroundColor Red
    exit 1
}

Write-Host "[Check] Python ..." -ForegroundColor Yellow
try {
    $pyVersion = (python --version) 2>&1
    Write-Host "  $pyVersion" -ForegroundColor Green
} catch {
    Write-Host "  [WARN] 'python' command not found on PATH." -ForegroundColor Yellow
    Write-Host "         The build may still succeed if PyInstaller is on PATH." -ForegroundColor Yellow
}

Write-Host "[Check] Source files ..." -ForegroundColor Yellow
$required = @()
if (-not $SkipService)   { $required += $ServiceScript }
if (-not $SkipProxy)     { $required += $ProxyScript }
if (-not $SkipProxyTool) { $required += $ProxyToolScript }
if (-not $SkipTest)      { $required += $TestScript }

if ($required.Count -eq 0) {
    Write-Host "  [ERROR] All build targets were skipped. Nothing to do." -ForegroundColor Red
    exit 1
}

foreach ($f in $required) {
    if (-not (Test-Path -LiteralPath $f)) {
        Write-Host "  [ERROR] Source file not found: $f" -ForegroundColor Red
        exit 1
    }
    Write-Host "  [OK] $f" -ForegroundColor Green
}

Write-Host ""

# ---------------------------------------------------------------------------
# Clean old build artifacts
# ---------------------------------------------------------------------------
if (Test-Path -LiteralPath $BuildDir) {
    Write-Host "[Clean] Removing old build directory ..." -ForegroundColor Yellow
    Remove-Item -LiteralPath $BuildDir -Recurse -Force
}

foreach ($spec in $SpecFiles) {
    if (Test-Path -LiteralPath $spec) {
        Remove-Item -LiteralPath $spec -Force
        Write-Host "[Clean] Removed $spec" -ForegroundColor Yellow
    }
}

Write-Host ""

# ---------------------------------------------------------------------------
# Helper: run one PyInstaller invocation and fail fast on error
# ---------------------------------------------------------------------------
function Invoke-PyInstaller {
    param(
        [Parameter(Mandatory = $true)]
        [string] $Label,

        [Parameter(Mandatory = $true)]
        [string[]] $Arguments
    )

    Write-Host "===========================================================" -ForegroundColor Cyan
    Write-Host " $Label" -ForegroundColor Cyan
    Write-Host "===========================================================" -ForegroundColor Cyan
    Write-Host ""

    & pyinstaller @Arguments

    if ($LASTEXITCODE -ne 0) {
        Write-Host ""
        Write-Host "[ERROR] $Label failed (exit code $LASTEXITCODE)." -ForegroundColor Red
        exit $LASTEXITCODE
    }

    Write-Host ""
    Write-Host "[OK] $Label complete" -ForegroundColor Green
    Write-Host ""
}

# ---------------------------------------------------------------------------
# 1. Build llm_service.exe
#
#    llama_cpp is bundled in full because it contains native shared
#    libraries. lingofuse is bundled as a package so that _lf_native
#    and the pure-Python wrappers are always present.
# ---------------------------------------------------------------------------
if (-not $SkipService) {
    Invoke-PyInstaller -Label "[1/4] Building llm_service.exe" -Arguments @(
        "--onefile",
        "--name", "llm_service",
        "--paths", $SourceDir,
        "--collect-all", "llama_cpp",
        "--collect-all", "lingofuse",
        "--hidden-import", "llama_cpp",
        "--hidden-import", "lingofuse",
        "--hidden-import", "jinja2",
        "--noconfirm",
        $ServiceScript
    )
} else {
    Write-Host "[Skip] llm_service.exe (disabled by -SkipService)" -ForegroundColor DarkGray
    Write-Host ""
}

# ---------------------------------------------------------------------------
# 2. Build llm_proxy.exe
#
#    Pure-text forwarder. Uses the standard-library http.client for SSE
#    streaming; requests is only used to probe /v1/models.
# ---------------------------------------------------------------------------
if (-not $SkipProxy) {
    Invoke-PyInstaller -Label "[2/4] Building llm_proxy.exe" -Arguments @(
        "--onefile",
        "--name", "llm_proxy",
        "--paths", $SourceDir,
        "--collect-all", "lingofuse",
        "--hidden-import", "lingofuse",
        "--hidden-import", "requests",
        "--hidden-import", "http.client",
        "--hidden-import", "ssl",
        "--noconfirm",
        $ProxyScript
    )
} else {
    Write-Host "[Skip] llm_proxy.exe (disabled by -SkipProxy)" -ForegroundColor DarkGray
    Write-Host ""
}

# ---------------------------------------------------------------------------
# 3. Build llm_proxy_tool.exe
#
#    LingoFuse LLM Tool Bridge (LTB): same as llm_proxy.exe plus
#    server-side MCP tool execution. Depends on language_middleware,
#    which is an optional sibling module in the same directory. It is
#    added explicitly as a hidden import because PyInstaller's static
#    analysis cannot see the try/except import guard.
# ---------------------------------------------------------------------------
if (-not $SkipProxyTool) {
    Invoke-PyInstaller -Label "[3/4] Building llm_proxy_tool.exe" -Arguments @(
        "--onefile",
        "--name", "llm_proxy_tool",
        "--paths", $SourceDir,
        "--collect-all", "lingofuse",
        "--hidden-import", "lingofuse",
        "--hidden-import", "language_middleware",
        "--hidden-import", "requests",
        "--hidden-import", "http.client",
        "--hidden-import", "ssl",
        "--noconfirm",
        $ProxyToolScript
    )
} else {
    Write-Host "[Skip] llm_proxy_tool.exe (disabled by -SkipProxyTool)" -ForegroundColor DarkGray
    Write-Host ""
}

# ---------------------------------------------------------------------------
# 4. Build llm_test.exe
# ---------------------------------------------------------------------------
if (-not $SkipTest) {
    Invoke-PyInstaller -Label "[4/4] Building llm_test.exe" -Arguments @(
        "--onefile",
        "--name", "llm_test",
        "--paths", $SourceDir,
        "--collect-all", "lingofuse",
        "--hidden-import", "lingofuse",
        "--noconfirm",
        $TestScript
    )
} else {
    Write-Host "[Skip] llm_test.exe (disabled by -SkipTest)" -ForegroundColor DarkGray
    Write-Host ""
}

# ---------------------------------------------------------------------------
# Build result summary
# ---------------------------------------------------------------------------
Write-Host "===========================================================" -ForegroundColor Cyan
Write-Host " Build complete" -ForegroundColor Green
Write-Host "===========================================================" -ForegroundColor Cyan
Write-Host ""

$expected = @()
if (-not $SkipService)   { $expected += "llm_service.exe" }
if (-not $SkipProxy)     { $expected += "llm_proxy.exe" }
if (-not $SkipProxyTool) { $expected += "llm_proxy_tool.exe" }
if (-not $SkipTest)      { $expected += "llm_test.exe" }

$missing = 0
foreach ($name in $expected) {
    $path = Join-Path $OutputDir $name
    if (Test-Path -LiteralPath $path) {
        $sizeMB = [math]::Round((Get-Item -LiteralPath $path).Length / 1MB, 2)
        Write-Host ("  [OK] {0,-24} ({1} MB)" -f $name, $sizeMB) -ForegroundColor Green
    } else {
        Write-Host ("  [MISSING] {0}" -f $name) -ForegroundColor Red
        $missing++
    }
}

Write-Host ""
Write-Host "Output directory: $OutputDir" -ForegroundColor Yellow
Write-Host ""

if ($missing -gt 0) {
    Write-Host "One or more expected executables were not produced." -ForegroundColor Red
    exit 1
}

Write-Host "Runtime requirements (must be present on PATH or next to the EXEs):" -ForegroundColor Yellow
Write-Host "  - LingoFuse64.dll        LingoFuse core dynamic library" -ForegroundColor Gray
Write-Host "  - z_ipc_64.dll           IPC engine dependency" -ForegroundColor Gray
Write-Host "  - VC++ Redistributable   Visual Studio 2022 runtime" -ForegroundColor Gray
Write-Host ""

Write-Host "llm_service.exe additionally requires:" -ForegroundColor Yellow
Write-Host "  - A GGUF model file; default name expected in the working" -ForegroundColor Gray
Write-Host "    directory is:" -ForegroundColor Gray
Write-Host "        NVIDIA-Nemotron-3.5-Lightning-30B-A3B-UD-IQ4_NL.gguf" -ForegroundColor Gray
Write-Host "  - Or pass an explicit path via --model-path." -ForegroundColor Gray
Write-Host ""

Write-Host "llm_proxy.exe additionally requires:" -ForegroundColor Yellow
Write-Host "  - An OpenAI-compatible backend (LM Studio / Ollama / vLLM / cloud API)." -ForegroundColor Gray
Write-Host "  - Specify the backend base URL via --backend-url." -ForegroundColor Gray
Write-Host ""

Write-Host "llm_proxy_tool.exe additionally requires:" -ForegroundColor Yellow
Write-Host "  - The same backend requirement as llm_proxy.exe." -ForegroundColor Gray
Write-Host "  - A running MCP tool provider on the LingoFuse network" -ForegroundColor Gray
Write-Host "    (pascal_agent_service.exe + pascal_agent_api.exe) if tool" -ForegroundColor Gray
Write-Host "    execution is desired. Without it, the executable behaves" -ForegroundColor Gray
Write-Host "    exactly like llm_proxy.exe." -ForegroundColor Gray
Write-Host "  - Use --no-tools to disable tool handling explicitly." -ForegroundColor Gray
Write-Host ""

Write-Host "Done." -ForegroundColor Green
Write-Host ""