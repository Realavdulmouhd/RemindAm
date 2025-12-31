# ADR-0002: Navigation structure and the iOS glass bar

**Status:** Accepted for prototype, 2026-11-30

## Context

Four screen types: Home, Customer, Add Entry, Settings. Customer is a detail page and Add Entry is an action, so neither should be a tab. The owner wants a floating Liquid Glass-style bar on iOS.

Findings, checked on 2026-11-30:
- Flutter stable has **no** official Liquid Glass support. flutter/flutter#170310 is open, and the shader work sits on a branch (#197365, open).
- Flutter does not expose iOS **Reduce Transparency** (#196170, open).
- Third-party packages exist that embed native SwiftUI glass through platform views (for example `liquid_glass_native`, `cupertino_native_better`) or draw glass with shaders (`liquid_glass_renderer` 1.0.0-dev.3, a pre-release). None has been tested on our devices yet.

## Decision

- Tabs: **Home, Customers, Settings**. Each tab has its own navigator, so its stack and scroll position survive tab switches.
- **Add Entry** is a separate round button beside the iOS bar, and an extended floating button on Android.
- **iOS:** a floating pill bar with a blur and tint behind it. It is a **custom glass approximation, not Apple's Liquid Glass**, and the app's Settings screen says so.
- **iOS with Reduce Transparency or Increase Contrast:** the same bar on a solid surface. Reduce Transparency is read through a small method channel in `AppDelegate.swift`. If the channel fails, the solid bar is used.
- **Reduce Motion:** the selection surface jumps instead of sliding.
- **Android:** the Material navigation bar on a solid surface, with system back handled per tab. Back pops the current tab's stack first, then returns to Home, then leaves the app.
- The choice sits behind the `NavStyle` enum in `app/lib/src/shell/nav_bar.dart`, so a native glass bridge can replace the approximation without touching any screen.

## Alternatives

- A native glass package now: rejected until it is tested on a real iPhone for accessibility, touch, scrolling and performance.
- Four tabs including Add Entry: rejected because an action is not a place.

## Consequences

Blur costs GPU time. It must be measured on a real iPhone. Android does not use blur.

## Revisit when

Flutter ships Liquid Glass in `cupertino_ui`, or a native package passes device testing.
