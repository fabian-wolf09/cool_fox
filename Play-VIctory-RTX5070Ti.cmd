@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem System-tuned high-FPS launcher for:
rem   CPU : AMD Ryzen 7 9700X (8C/16T Zen 5, native 512-bit AVX-512)
rem   GPU : NVIDIA GeForce RTX 5070 Ti (16 GB GDDR7 VRAM, Blackwell)
rem   RAM : 32 GB DDR5 (Pareto residency enabled)
rem   OS  : Windows 11 26H2 (native D3D12 SM 6.6 bindless heaps)
if not "%~1"=="" if /i not "%~1"=="pareto-residency" (
  echo Usage: Play-VIctory-RTX5070Ti.cmd [pareto-residency] 1>&2
  exit /b 2
)
set "_cfg_game_dir="
if not defined VICTORY_GAME_DIR if exist "%~dp0victory.toml" (
  for /f "usebackq eol=# tokens=1,* delims==" %%A in ("%~dp0victory.toml") do (
    for /f "tokens=1" %%K in ("%%A") do if /i "%%K"=="game_dir" (
      for /f "tokens=* delims= " %%V in ("%%B") do set "_cfg_game_dir=%%~V"
    )
  )
)
if defined _cfg_game_dir set "VICTORY_GAME_DIR=%_cfg_game_dir:'=%"
if not defined VICTORY_GAME_DIR (
  echo Set VICTORY_GAME_DIR or configure game_dir in victory.toml. 1>&2
  exit /b 2
)
if not exist "%VICTORY_GAME_DIR%\game_scarlett_master.exe" (
  echo game_scarlett_master.exe not found in VICTORY_GAME_DIR: "%VICTORY_GAME_DIR%" 1>&2
  exit /b 2
)
rem Prefer the locally built Zen 5 native release binary.
set "runner=%~dp0target\release\victory.exe"
if not exist "%runner%" set "runner=%~dp0victory-3d-rtx-pareto-residency.exe"
if not exist "%runner%" (
  echo Build first: cargo build --release --locked -p victory 1>&2
  exit /b 2
)

rem Cache & lighting
if not defined VICTORY_AMBIENT_AIR set "VICTORY_AMBIENT_AIR=1.5"
if not defined VICTORY_CACHE_DIR set "VICTORY_CACHE_DIR=%LOCALAPPDATA%\VIctory\cache-pareto"
if not defined VICTORY_AMBIENT set "VICTORY_AMBIENT=constant:0.8"

rem Output resolution & sharpness for 2560x1440 monitor + RTX 5070 Ti 16 GB:
rem Native 1440p output with 0.75 render scale (= 1920x1080 internal, vs blurry
rem 1280x720 at 1080p*2/3) for sharp mip LOD and textures without 4K VRAM pressure.
rem Override with e.g. set VICTORY_RENDER_SCALE=1.0 for full native 1440p.
if not defined VICTORY_OUTPUT set "VICTORY_OUTPUT=2560x1440"
if not defined VICTORY_RENDER_SCALE set "VICTORY_RENDER_SCALE=0.75"

rem CRITICAL: keep async submission enabled even with VICTORY_THIN=0 so
rem submission prep never blocks the title's render thread (and Port 7 works).
if not defined VICTORY_ASYNC_SUBMIT set "VICTORY_ASYNC_SUBMIT=1"
if not defined VICTORY_SUBMIT_FRAMES set "VICTORY_SUBMIT_FRAMES=1"

rem Core GPU relay & submission pipeline (tested stable on NVIDIA)
if not defined VICTORY_TEXTURE_NO_WAIT set "VICTORY_TEXTURE_NO_WAIT=1"
if not defined VICTORY_RELAY set "VICTORY_RELAY=2"
if not defined VICTORY_WIDE_BACK set "VICTORY_WIDE_BACK=1"
if not defined VICTORY_CARD_REHASH_RUNS set "VICTORY_CARD_REHASH_RUNS=1"
if not defined VICTORY_JOIN_COPIES set "VICTORY_JOIN_COPIES=1"
if not defined VICTORY_INDIRECT_WINDOW set "VICTORY_INDIRECT_WINDOW=1"
if not defined VICTORY_RELAY_COPY set "VICTORY_RELAY_COPY=1"
if not defined VICTORY_CARD_STEPS set "VICTORY_CARD_STEPS=2"
if not defined VICTORY_INDIRECT_BATCH set "VICTORY_INDIRECT_BATCH=2"
if not defined VICTORY_MAP_THREADS set "VICTORY_MAP_THREADS=1"
if not defined VICTORY_CARD_AWAKE set "VICTORY_CARD_AWAKE=1"
if not defined VICTORY_SHOW_AFTER set "VICTORY_SHOW_AFTER=1"
if not defined VICTORY_LIBRARY_STORE_LATER set "VICTORY_LIBRARY_STORE_LATER=1"
if not defined VICTORY_PIPELINE_WAIT_MS set "VICTORY_PIPELINE_WAIT_MS=0"

rem Fast async texture streaming (4 below-normal copy-queue workers, 96 MiB in-flight)
if not defined VICTORY_UPLOAD_AHEAD set "VICTORY_UPLOAD_AHEAD=1"
if not defined VICTORY_UPLOAD_AHEAD_THREADS set "VICTORY_UPLOAD_AHEAD_THREADS=4"
if not defined VICTORY_UPLOAD_AHEAD_MB set "VICTORY_UPLOAD_AHEAD_MB=96"

rem Fast DirectStorage BCPack decompression & NVMe I/O without starving frame threads
if not defined VICTORY_DSTORAGE_WORKERS set "VICTORY_DSTORAGE_WORKERS=10"
if not defined VICTORY_DSTORAGE_PRIORITY set "VICTORY_DSTORAGE_PRIORITY=below"
if not defined VICTORY_DSTORAGE_STAGING_MB set "VICTORY_DSTORAGE_STAGING_MB=512"

rem Stop NVIDIA D3D12 background shader recompile threads from stealing cores
rem and stalling frames for minutes after loading.
if not defined VICTORY_D3D12_BACKGROUND set "VICTORY_D3D12_BACKGROUND=0"

rem Crisp, fast-streaming textures on Zen 5 (VAES+AVX-512 texture digest):
rem - VICTORY_TEXTURE_GUARD=0 eliminates skin/phone/decal colour noise from blind writes.
rem - Faster partial-mip & in-place rechecks promote high-res mips ~3-5x sooner.
rem - Larger stage & early preload budgets drain world texture backlogs rapidly.
if not defined VICTORY_TEXTURE_GUARD set "VICTORY_TEXTURE_GUARD=0"
if not defined VICTORY_RECHECK_FAST set "VICTORY_RECHECK_FAST=1"
if not defined VICTORY_PARTIAL_RECHECK_FRAMES set "VICTORY_PARTIAL_RECHECK_FRAMES=6"
if not defined VICTORY_EARLY_TEXTURES_MS set "VICTORY_EARLY_TEXTURES_MS=24"
if not defined VICTORY_TEXTURE_STAGE_MS set "VICTORY_TEXTURE_STAGE_MS=45"
if not defined VICTORY_TEXTURE_STAGE_MB set "VICTORY_TEXTURE_STAGE_MB=128"

rem 16 GB VRAM tuning (RTX 5070 Ti): maximize sharp texture residency while
rem avoiding WDDM PCIe paging ("the card has no room for more").
if not defined VICTORY_LEVELS_ON_DEMAND set "VICTORY_LEVELS_ON_DEMAND=1"
if not defined VICTORY_LEVELS_MIN_KB set "VICTORY_LEVELS_MIN_KB=2048"
if not defined VICTORY_CARD_BUFFERS_MIN_KB set "VICTORY_CARD_BUFFERS_MIN_KB=64"
if not defined VICTORY_CARD_BUFFERS_MB set "VICTORY_CARD_BUFFERS_MB=1024"
if not defined VICTORY_CARD_ROOM_FOR_TARGETS_MB set "VICTORY_CARD_ROOM_FOR_TARGETS_MB=2560"
if not defined VICTORY_TEXTURE_ROOM_PERCENT set "VICTORY_TEXTURE_ROOM_PERCENT=95"

rem Ryzen 7 9700X (8C/16T Zen 5, 32 GB RAM) balanced worker sizing:
rem Avoid oversubscribing 8 physical cores alongside the title's 7 threads + submit thread.
if not defined VICTORY_LAND_THREADS set "VICTORY_LAND_THREADS=4"
if not defined VICTORY_UNDER_THREADS set "VICTORY_UNDER_THREADS=4"
if not defined VICTORY_VIEW_THREADS set "VICTORY_VIEW_THREADS=4"
if not defined VICTORY_PIPELINE_WORKERS set "VICTORY_PIPELINE_WORKERS=6"
if not defined VICTORY_WIDE_SPIN set "VICTORY_WIDE_SPIN=0"

rem Safe NVIDIA defaults for renderer ports & async list translation.
rem Ports 6 & 7 save 2-5 ms/frame safely on NVIDIA.
if not defined VICTORY_PORT_GUARD set "VICTORY_PORT_GUARD=1"
if not defined VICTORY_PORT_JOURNAL set "VICTORY_PORT_JOURNAL=1"
rem Opt-in speed experiments on 16 GB RTX 5070 Ti (override via env before calling):
rem   set VICTORY_PORT_CONSTANTS=1    (~6 ms saved)
rem   set VICTORY_PORT_CBV=1          (~4.7 ms saved; re-keys shader cache)
rem   set VICTORY_THIN=1              (async list translation; set VICTORY_THIN_THREADS=5)
rem   set VICTORY_JOIN_PARTS=8        (parallel submission join)
rem   set VICTORY_RENDER_SCALE=1.0    (full native 2560x1440 render resolution)
rem   set VICTORY_TEXTURE_GUARD=1     (save a few ms CPU if skin/phone noise is absent)
rem   set VICTORY_FRAME_INTERVAL_MS=16.667 (60 FPS frame pacing)
if not defined VICTORY_THIN set "VICTORY_THIN=0"
if not defined VICTORY_JOIN_PARTS set "VICTORY_JOIN_PARTS=0"
if not defined VICTORY_PORT_CONSTANTS set "VICTORY_PORT_CONSTANTS=0"
if not defined VICTORY_PORT_CBV set "VICTORY_PORT_CBV=0"

rem Live F3 performance panel + concise 5-second FPS/CPU/GPU/VRAM breakdown in console.
if not defined VICTORY_PANEL set "VICTORY_PANEL=1"
if not defined VICTORY_LOG if not defined RUST_LOG set "VICTORY_LOG=victory_gpu::host=info,victory_gpu::queue::behind=info,warn"
"%runner%" run "%VICTORY_GAME_DIR%\game_scarlett_master.exe" --console series-x --execute
exit /b %errorlevel%
