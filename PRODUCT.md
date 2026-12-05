# Product

<!-- impeccable:product-schema 1 -->

## Platform

ios

## Stack

SwiftUI native macOS desktop app (SwiftPM release bundle `.app`, macOS 14+).

## Users

Solo video creator / tech content producer working on macOS who repeatedly produces 4:3 and 3:4 covers for short-form and long-form videos (e.g., Douyin, Bilibili, Xiaohongshu) featuring their own portrait and bold title typography.

## Product Purpose

Turn a single video topic into matched 4:3 horizontal and 3:4 vertical video covers without stretching or losing visual elements:
1. Call a user-configured OpenAI-compatible text LLM to distill the video topic into a punchy, non-redundant main title and subtitle.
2. Call an image generation model (defaulting to Volcengine Ark Seedream 5.5, 1K tier `1152x864` for 4:3, watermark disabled) using a saved or dropped character reference photo and a customizable prompt template.
3. Preview the 4:3 cover immediately, then either manually trigger or auto-chain 3:4 vertical outpainting/recomposition (`864x1152` at 1K tier) using the generated 4:3 cover as the reference image so portrait and horizontal covers stay consistent without squashing or cropping.

## Positioning

A focused, local-first creator desktop studio rather than a web wrapper or generic AI chat client: zero cloud lock-in, full control over both the text-splitting LLM endpoint and the image-generation API, local preset libraries for reference portraits and prompt templates, and deterministic 4:3-to-3:4 aspect-safe cover pairing at cost-efficient 1K default resolution.

## Operating Context

- Runs locally as a standalone macOS `.app` (`CoverStudio.app`).
- All API keys, reference portrait presets, prompt templates, and generated cover history are persisted locally under `~/Library/Application Support/CoverStudio/`.
- Core daily loop: pick or confirm default portrait + prompt preset, paste a video topic, run 1-click pipeline (Text LLM -> 4:3 -> optional/manual 3:4), inspect both covers side by side, tweak split titles for quick re-rolls if needed, and export the pair cleanly named by topic.

## Capabilities and Constraints

- Default image resolution tier: **1K** (`1152x864` for 4:3, `864x1152` for 3:4), with optional higher-resolution choices available in settings.
- Watermark disabled by default (`watermark = false`).
- Two-step workflow with optional auto-chain toggle: generate 4:3 first by default so the user can approve before spending a 3:4 generation, or enable auto-chain for hands-free 4:3 -> 3:4 execution.
- Custom OpenAI-compatible Text LLM configuration (Base URL, API Key, Model, Temperature, connection test) plus toggle to bypass title splitting if desired.
- Custom Image Generation API configuration (defaulting to Volcengine Ark Seedream 5.5 `doubao-seedream-5-5-261028`, Base URL, API Key, Model ID, resolution, watermark toggle, connection test).
- Multi-preset management: multiple named character reference photos (with default star and drag-and-drop import) and multiple prompt templates (title-split system prompt, 4:3 template with `{{topic}}`/`{{main_title}}`/`{{sub_title}}`, 3:4 expansion template).
- Local disk history with search, side-by-side preview, prompt inspection, re-generation of 3:4 from any historical 4:3, and 1-click pair export.

## Product Principles

- **Zero element loss across ratios**: 3:4 covers are recomposed from the 4:3 result rather than cropped or stretched.
- **Cost-conscious speed**: 1K resolution default and two-step approval gate prevent wasted image credits.
- **Full user sovereignty**: both text and image endpoints, keys, prompts, and reference photos are user-owned and locally persisted.
- **Creator flow over form clutter**: keep the workspace focused on the topic, the visual assets, and the 4:3 / 3:4 comparison canvas.
