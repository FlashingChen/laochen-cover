---
name: CoverStudio
description: Darkroom theater poster-wall design system for a local macOS 4:3 and 3:4 video cover studio.
colors:
  obsidian-ground: "#0B0E13"
  theater-surface: "#151922"
  elevated-surface: "#1F2430"
  hover-surface: "#262C3B"
  hairline-border: "#2A303D"
  subtle-border: "#1D222C"
  crisp-ink: "#E6E6E8"
  slate-secondary: "#A4A9B3"
  muted-dim: "#6B7280"
  theater-gold: "#FFC857"
  gold-ink: "#0B0E13"
  extended-cobalt: "#60A5FA"
  signal-success: "#34D399"
  signal-danger: "#F87171"
typography:
  display:
    fontFamily: "SF Pro Display, -apple-system, BlinkMacSystemFont, sans-serif"
    fontSize: "20px"
    fontWeight: 700
    lineHeight: 1.2
    letterSpacing: "0em"
  headline:
    fontFamily: "SF Pro Display, -apple-system, BlinkMacSystemFont, sans-serif"
    fontSize: "15px"
    fontWeight: 700
    lineHeight: 1.3
    letterSpacing: "0em"
  body:
    fontFamily: "SF Pro Text, -apple-system, BlinkMacSystemFont, sans-serif"
    fontSize: "13px"
    fontWeight: 400
    lineHeight: 1.4
    letterSpacing: "0em"
  label:
    fontFamily: "SF Pro Text, ui-monospace, SFMono-Regular, monospace"
    fontSize: "11px"
    fontWeight: 600
    lineHeight: 1.2
    letterSpacing: "0.02em"
rounded:
  pill: "8px"
  control: "10px"
  card: "14px"
spacing:
  xs: "6px"
  sm: "10px"
  md: "16px"
  lg: "24px"
components:
  button-primary:
    backgroundColor: "{colors.theater-gold}"
    textColor: "{colors.gold-ink}"
    rounded: "{rounded.control}"
    padding: "10px 18px"
  button-ghost:
    backgroundColor: "{colors.elevated-surface}"
    textColor: "{colors.crisp-ink}"
    rounded: "{rounded.pill}"
    padding: "7px 12px"
  input-field:
    backgroundColor: "{colors.obsidian-ground}"
    textColor: "{colors.crisp-ink}"
    rounded: "{rounded.pill}"
    padding: "9px 12px"
---

# Design System: CoverStudio

## Overview

**Creative North Star: "The Theater Poster Wall"**

CoverStudio replaces generic desktop utility chrome with an obsidian-black creator screening room where generated 4:3 and 3:4 video covers act as the primary luminous artifacts. The interface recedes into calibrated dark slate surfaces so high-contrast cover artwork reads without color cast, framed by a single floating command bar above and a horizontal history filmstrip below.

- **Key Characteristics:**
  - Deep `#0B0E13` matte stage surrounding proportional 4:3 and 3:4 poster frames.
  - 1px hairline borders (`#2A303D`) separating controls from previews instead of heavy shadows or nested gray boxes.
  - Warm Theater Gold (`#FFC857`) reserved strictly for primary generation CTAs, active navigation outlines, and focused poster edges.

## Colors

A restrained dark cinema palette where only generated cover artwork and focused state rings carry high saturation.

### Primary
- **Theater Gold** (`{colors.theater-gold}`): Primary generation CTA fill, active tab outline, default preset star badge, and active 4:3 poster border.
- **Gold Ink** (`{colors.gold-ink}`): High-contrast foreground ink on Theater Gold buttons and badges.

### Secondary
- **Extended Cobalt** (`{colors.extended-cobalt}`): Dedicated solely to 3:4 vertical extension badges, sub-title markers, and 3:4 focus outlines.

### Neutral
- **Obsidian Ground** (`{colors.obsidian-ground}`): Full-window screening background and recessed input well fill.
- **Theater Surface** (`{colors.theater-surface}`): Floating command bar, header chrome, settings cards, and empty poster mats.
- **Elevated Surface** (`{colors.elevated-surface}`): Secondary ghost buttons, active preset items, and interactive chips.
- **Hairline Border** (`{colors.hairline-border}`): 1px structural framing across cards, buttons, and inputs.
- **Crisp Ink** (`{colors.crisp-ink}`): Primary headings, topic text, and active nav labels.
- **Slate Secondary** (`{colors.slate-secondary}`): Metadata, section descriptions, and inactive navigation items.

### Named Rules
**The Illuminated Subject Rule.** Interface chrome stays below 15% luminance (`#0B0E13`–`#1F2430`) so generated cover posters carry all visual drama.

## Typography

**Display Font:** SF Pro Display (`-apple-system`, system macOS sans)
**Body Font:** SF Pro Text (`-apple-system`, system macOS sans)
**Label/Mono Font:** SF Mono (`ui-monospace`, tabular figures for pixel dimensions `1152 × 864` and `864 × 1152`)

**Character:** Crisp native Apple system typography paired with monospaced dimension readouts and prompt template editors.

### Hierarchy
- **Display** (`700`, `20px`, `1.2`): Top-level view titles in Presets and Settings.
- **Headline** (`700`, `15px`, `1.3`): Settings card headers and section titles.
- **Body** (`400`, `13px`, `1.4`): Topic inputs, template editors, and configuration rows.
- **Label** (`600`, `11px`, `+0.02em`): Ratio dimensions, chip labels, and status pills.

## Layout

Unified hidden-titlebar macOS window (`minWidth: 1180`, `minHeight: 760`) anchored by a `52px` top navigation bar. The primary Studio stage stacks a single floating command bar (`10px` inner padding), optional inline split-title editor strip, centered proportional `4:3` and `3:4` poster frames locked to equal height (`frameH`), and a horizontal scrolling history filmstrip (`152×114` tiles) docked at the bottom.

## Elevation & Depth

Surfaces rely primarily on tonal stepping (`#0B0E13` → `#151922` → `#1F2430`) and `1px` `#2A303D` hairline borders rather than drop shadows. Soft ambient elevation (`0 8px 18px rgba(0,0,0,0.45)`) appears only behind rendered cover images and floating toast pills.

## Shapes

- **Cards & Command Bar:** `14px` corner radius (`{rounded.card}`).
- **Primary CTA & Poster Frames:** `10px`–`12px` corner radius (`{rounded.control}`).
- **Ghost Buttons, Inputs & Filmstrip Tiles:** `8px`–`9px` corner radius (`{rounded.pill}`), with `Capsule` reserved for compact status badges.

## Components

### Buttons
- **Shape:** `10px` radius on primary CTA; `8px` radius on secondary ghost actions.
- **Primary:** Theater Gold (`#FFC857`) background with Obsidian (`#0B0E13`) bold `13px` ink and `10px 18px` padding; scales subtly (`0.985`) on press.
- **Ghost:** Elevated Surface (`#1F2430`) fill with `1px` `#2A303D` border (or `#FFC857` border when highlighted).

### Inputs / Fields
- **Style:** Obsidian Ground (`#0B0E13`) well, `8px` radius, `1px` `#2A303D` stroke, `9px 12px` padding.
- **Focus:** Border shifts to `#FFC857` on active focus or drag-drop target.

### Navigation
- Compact horizontal segmented bar inside the `52px` unified top bar (`创作舞台`, `底图与预设`, `历史记录`, `API 配置`) with `#1F2430` active fill and `#FFC857` 1px highlight stroke.

### Poster Stage & Filmstrip
- **Dual-Poster Stage:** Equal-height `4:3` (`1152×864`) and `3:4` (`864×1152`) frames side by side; hover lifts (`1.012x`) and illuminates the `1.5px` accent frame.
- **History Filmstrip:** Horizontal scroll of `152×114` 4:3 thumbnails; unselected tiles dim slightly (`0.72` opacity) while active/hovered tiles lift to full brightness with `#FFC857` stroke.

## Do's and Don'ts

### Do:
- **Do** keep the 4:3 and 3:4 poster frames aligned on one shared horizontal baseline height (`frameH`) regardless of aspect ratio.
- **Do** render pixel dimensions (`1152 × 864`, `864 × 1152`) with `.monospacedDigit()`.

### Don't:
- **Don't** fall back to default macOS light-gray `Form(.grouped)` or `NavigationSplitView` sidebars.
- **Don't** stretch or crop 4:3 into 3:4 in preview thumbnails; always preserve exact `4:3` and `3:4` frame proportions.
