/**
 * Main interactive controller for MacLink Hotspot docs site.
 * Uses vendored GSAP + ScrollTrigger and local Three.js (zero external scripts).
 * All DOM and SVG updates use safe node creation and textContent APIs.
 */
import { MODES } from "./data.js";

const THEME_KEY = "maclink-theme-v1";
const SVG_NS = "http://www.w3.org/2000/svg";

const reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
const gsap = window.gsap;
const ScrollTrigger = window.ScrollTrigger;
if (gsap && ScrollTrigger) {
  gsap.registerPlugin(ScrollTrigger);
}

function el(tag, className, text) {
  const node = document.createElement(tag);
  if (className) node.className = className;
  if (typeof text === "string") node.textContent = text;
  return node;
}

function svgEl(tag, attrs, text) {
  const node = document.createElementNS(SVG_NS, tag);
  if (attrs) {
    Object.entries(attrs).forEach(([k, v]) => {
      node.setAttribute(k, String(v));
    });
  }
  if (typeof text === "string") node.textContent = text;
  return node;
}

function initTheme() {
  const btn = document.getElementById("theme-toggle");
  try {
    const saved = window.localStorage.getItem(THEME_KEY);
    if (saved === "light" || saved === "dark") {
      document.documentElement.dataset.theme = saved;
    }
  } catch {
    // Ignore storage access errors in restricted contexts
  }

  function currentTheme() {
    if (document.documentElement.dataset.theme) {
      return document.documentElement.dataset.theme;
    }
    return window.matchMedia("(prefers-color-scheme: light)").matches ? "light" : "dark";
  }

  function syncLabel() {
    if (!btn) return;
    const mode = currentTheme();
    btn.textContent = mode === "dark" ? "Paper" : "Dark";
    btn.setAttribute(
      "aria-label",
      mode === "dark" ? "Switch to warm paper light theme" : "Switch to darkroom theme"
    );
  }

  syncLabel();
  if (btn) {
    btn.addEventListener("click", () => {
      const next = currentTheme() === "dark" ? "light" : "dark";
      document.documentElement.dataset.theme = next;
      try {
        window.localStorage.setItem(THEME_KEY, next);
      } catch {
        // Ignore storage errors
      }
      syncLabel();
    });
  }
}

function initScrollRail() {
  const fill = document.getElementById("scroll-rail-fill");
  if (!fill) return;
  const update = () => {
    const max = Math.max(1, document.documentElement.scrollHeight - window.innerHeight);
    const ratio = Math.max(0, Math.min(1, window.scrollY / max));
    fill.style.transform = `scaleX(${ratio.toFixed(4)})`;
  };
  update();
  window.addEventListener("scroll", update, { passive: true });
}

function buildTopologySvg() {
  const svg = svgEl("svg", {
    class: "topo-svg",
    viewBox: "0 0 980 260",
    role: "img",
    "aria-label": "Signal topology diagram for active MacLink Hotspot mode",
  });

  // Outer architectural blueprint frame + registration hairlines
  svg.appendChild(svgEl("rect", { class: "topo-frame-line", x: 1, y: 1, width: 978, height: 258 }));
  svg.appendChild(svgEl("line", { class: "topo-frame-line", x1: 312, y1: 1, x2: 312, y2: 42 }));
  svg.appendChild(svgEl("line", { class: "topo-frame-line", x1: 668, y1: 1, x2: 668, y2: 42 }));
  svg.appendChild(svgEl("line", { class: "topo-frame-line", x1: 1, y1: 42, x2: 979, y2: 42 }));

  // Column index headers
  svg.appendChild(svgEl("text", { class: "topo-kicker", x: 24, y: 26 }, "01 / Endpoint A (Android)"));
  svg.appendChild(svgEl("text", { class: "topo-kicker", x: 336, y: 26 }, "02 / Link & Transport Layer"));
  svg.appendChild(svgEl("text", { class: "topo-kicker", x: 692, y: 26 }, "03 / Endpoint B (macOS)"));

  // Left node box (24..244)
  const leftBox = svgEl("rect", { class: "topo-box topo-box-active", x: 24, y: 86, width: 220, height: 108 });
  const leftKicker = svgEl("text", { class: "topo-kicker", x: 42, y: 116 });
  const leftHeading = svgEl("text", { class: "topo-heading", x: 42, y: 144 });
  const leftSub = svgEl("text", { class: "topo-sub", x: 42, y: 170 });

  // Middle node box (380..600)
  const midBox = svgEl("rect", { class: "topo-box topo-box-active", x: 380, y: 86, width: 220, height: 108 });
  const midKicker = svgEl("text", { class: "topo-kicker", x: 398, y: 116 });
  const midHeading = svgEl("text", { class: "topo-heading", x: 398, y: 144 });
  const midSub = svgEl("text", { class: "topo-sub", x: 398, y: 170 });

  // Right node box (736..956)
  const rightBox = svgEl("rect", { class: "topo-box topo-box-active", x: 736, y: 86, width: 220, height: 108 });
  const rightKicker = svgEl("text", { class: "topo-kicker", x: 754, y: 116 });
  const rightHeading = svgEl("text", { class: "topo-heading", x: 754, y: 144 });
  const rightSub = svgEl("text", { class: "topo-sub", x: 754, y: 170 });

  // Single-stroke wires with generous 136px gaps for link labels
  const wireLeftBase = svgEl("line", { class: "topo-wire", x1: 244, y1: 140, x2: 380, y2: 140 });
  const wireLeftFlow = svgEl("line", { class: "topo-wire-active is-forward", x1: 244, y1: 140, x2: 380, y2: 140 });
  const wireRightBase = svgEl("line", { class: "topo-wire", x1: 600, y1: 140, x2: 736, y2: 140 });
  const wireRightFlow = svgEl("line", { class: "topo-wire-active is-forward", x1: 600, y1: 140, x2: 736, y2: 140 });

  // Sharp polygon arrowheads
  const arrowLeft = svgEl("polygon", { points: "372,135 380,140 372,145", fill: "currentColor" });
  const arrowRight = svgEl("polygon", { points: "728,135 736,140 728,145", fill: "currentColor" });

  // Centered wire labels (clear of boxes)
  const wireLeftText = svgEl("text", { class: "topo-link-label", x: 312, y: 124, "text-anchor": "middle" });
  const wireRightText = svgEl("text", { class: "topo-link-label", x: 668, y: 124, "text-anchor": "middle" });

  // Bottom status bar rule
  const footerLine = svgEl("line", { class: "topo-frame-line", x1: 1, y1: 222, x2: 979, y2: 222 });
  const statusTag = svgEl("text", { class: "topo-sub", x: 24, y: 245 });
  const dirTag = svgEl("text", { class: "topo-kicker", x: 956, y: 245, "text-anchor": "end" });

  // Crisp square corner registration ticks on active boxes
  const nodes = [
    leftBox, leftKicker, leftHeading, leftSub,
    midBox, midKicker, midHeading, midSub,
    rightBox, rightKicker, rightHeading, rightSub,
    wireLeftBase, wireLeftFlow, wireRightBase, wireRightFlow,
    arrowLeft, arrowRight,
    wireLeftText, wireRightText,
    footerLine, statusTag, dirTag,
  ];
  nodes.forEach((n) => svg.appendChild(n));

  function update(mode) {
    const isSage = mode.tone === "sage";
    const boxClass = isSage ? "topo-box topo-box-sage" : "topo-box topo-box-active";
    leftBox.setAttribute("class", boxClass);
    midBox.setAttribute("class", boxClass);
    rightBox.setAttribute("class", boxClass);

    leftKicker.textContent = mode.leftNode.kicker;
    leftHeading.textContent = mode.leftNode.heading;
    leftSub.textContent = mode.leftNode.sub;

    midKicker.textContent = mode.midNode.kicker;
    midHeading.textContent = mode.midNode.heading;
    midSub.textContent = mode.midNode.sub;

    rightKicker.textContent = mode.rightNode.kicker;
    rightHeading.textContent = mode.rightNode.heading;
    rightSub.textContent = mode.rightNode.sub;

    wireLeftText.textContent = mode.wireLeftLabel;
    wireRightText.textContent = mode.wireRightLabel;
    wireLeftText.setAttribute("class", isSage ? "topo-link-label-sage" : "topo-link-label");
    wireRightText.setAttribute("class", isSage ? "topo-link-label-sage" : "topo-link-label");

    if (mode.direction === "forward") {
      wireLeftFlow.setAttribute("class", "topo-wire-active is-forward");
      wireRightFlow.setAttribute("class", "topo-wire-active is-forward");
      arrowLeft.setAttribute("points", "372,135 380,140 372,145");
      arrowRight.setAttribute("points", "728,135 736,140 728,145");
      arrowLeft.setAttribute("fill", "var(--accent)");
      arrowRight.setAttribute("fill", "var(--accent)");
      dirTag.textContent = "Direction: Android -> macOS";
    } else if (mode.direction === "reverse") {
      wireLeftFlow.setAttribute("class", "topo-wire-active is-reverse");
      wireRightFlow.setAttribute("class", "topo-wire-active is-reverse");
      arrowLeft.setAttribute("points", "252,135 244,140 252,145");
      arrowRight.setAttribute("points", "608,135 600,140 608,145");
      arrowLeft.setAttribute("fill", "var(--accent)");
      arrowRight.setAttribute("fill", "var(--accent)");
      dirTag.textContent = "Direction: macOS -> Android";
    } else {
      wireLeftFlow.setAttribute("class", "topo-wire-sage");
      wireRightFlow.setAttribute("class", "topo-wire-sage");
      arrowLeft.setAttribute("points", "372,135 380,140 372,145");
      arrowRight.setAttribute("points", "728,135 736,140 728,145");
      arrowLeft.setAttribute("fill", "var(--sage)");
      arrowRight.setAttribute("fill", "var(--sage)");
      dirTag.textContent = "State: Stock Driver Restored";
    }

    statusTag.textContent = `Mode ${mode.index}: ${mode.linkLayer}`;
    svg.setAttribute("aria-label", `Signal topology diagram for ${mode.title}: ${mode.routingPath}`);
  }

  return { svg, update };
}

function initTopology() {
  const tablist = document.getElementById("topology-tablist");
  const svgMount = document.getElementById("topo-svg-mount");
  const titleEl = document.getElementById("topo-title");
  const descEl = document.getElementById("topo-desc");
  const routeEl = document.getElementById("topo-route");
  const layerEl = document.getElementById("topo-layer");
  const safetyEl = document.getElementById("topo-safety");
  const reqEl = document.getElementById("topo-req");
  const cmdEl = document.getElementById("topo-cmd");
  const panelEl = document.getElementById("topology-panel");
  if (!tablist || !svgMount) return () => {};

  const diagram = buildTopologySvg();
  svgMount.appendChild(diagram.svg);

  const tabButtons = [];

  function selectMode(modeId, shouldFocus = false) {
    const mode = MODES.find((m) => m.id === modeId) || MODES[0];

    tabButtons.forEach((btn) => {
      const active = btn.dataset.modeId === mode.id;
      btn.setAttribute("aria-selected", active ? "true" : "false");
      btn.tabIndex = active ? 0 : -1;
      if (active) {
        if (panelEl) panelEl.setAttribute("aria-labelledby", btn.id);
        btn.scrollIntoView({ block: "nearest", inline: "nearest" });
        if (shouldFocus) btn.focus();
      }
    });

    diagram.update(mode);
    if (titleEl) titleEl.textContent = mode.title;
    if (descEl) descEl.textContent = mode.description;
    if (routeEl) routeEl.textContent = mode.routingPath;
    if (layerEl) layerEl.textContent = mode.linkLayer;
    if (safetyEl) safetyEl.textContent = mode.safety;
    if (reqEl) reqEl.textContent = mode.requirement;
    if (cmdEl) cmdEl.textContent = mode.commandHint;

    if (gsap && !reducedMotion && panelEl) {
      gsap.fromTo(
        panelEl,
        { y: 6 },
        { y: 0, duration: 0.25, ease: "power2.out", clearProps: "transform" }
      );
    }
  }

  MODES.forEach((mode, idx) => {
    const btn = el("button", "topo-tab", mode.tabLabel);
    btn.type = "button";
    btn.id = `tab-${mode.id}`;
    btn.dataset.modeId = mode.id;
    btn.setAttribute("role", "tab");
    btn.setAttribute("aria-selected", idx === 0 ? "true" : "false");
    btn.tabIndex = idx === 0 ? 0 : -1;

    btn.addEventListener("click", () => selectMode(mode.id));
    btn.addEventListener("keydown", (ev) => {
      let nextIdx = -1;
      if (ev.key === "ArrowRight") nextIdx = (idx + 1) % MODES.length;
      if (ev.key === "ArrowLeft") nextIdx = (idx - 1 + MODES.length) % MODES.length;
      if (ev.key === "Home") nextIdx = 0;
      if (ev.key === "End") nextIdx = MODES.length - 1;
      if (nextIdx >= 0) {
        ev.preventDefault();
        selectMode(MODES[nextIdx].id, true);
      }
    });

    tablist.appendChild(btn);
    tabButtons.push(btn);
  });

  selectMode(MODES[0].id);
  return selectMode;
}

function initModeDoors(onInspectMode) {
  const container = document.getElementById("doors-corridor");
  const openAllBtn = document.getElementById("doors-open-all");
  const closeAllBtn = document.getElementById("doors-close-all");
  if (!container) return;

  const bayRefs = [];

  MODES.forEach((mode) => {
    const bay = el("article", "door-bay");
    bay.dataset.modeId = mode.id;

    // Interior revealed when door swings open
    const interior = el("div", "door-interior");

    const top = el("div", "door-interior-top");
    top.appendChild(el("span", "door-interior-idx", `Mode ${mode.index}`));
    const closeBtn = el("button", "door-close-btn", "Close");
    closeBtn.type = "button";
    closeBtn.setAttribute("aria-label", `Close Door ${mode.index}: ${mode.doorLabel}`);
    top.appendChild(closeBtn);

    const body = el("div");
    body.appendChild(el("h3", "door-interior-title", mode.doorLabel));

    const specs = el("dl", "door-specs");

    const layerRow = el("div", "door-spec-row");
    layerRow.appendChild(el("dt", "", "Link Layer"));
    layerRow.appendChild(el("dd", "mono", mode.linkLayer));

    const routeRow = el("div", "door-spec-row");
    routeRow.appendChild(el("dt", "", "Routing Path"));
    routeRow.appendChild(el("dd", "", mode.routingPath));

    const safetyRow = el("div", "door-spec-row");
    safetyRow.appendChild(el("dt", "", "Safety Posture"));
    safetyRow.appendChild(el("dd", "", mode.safety));

    specs.appendChild(layerRow);
    specs.appendChild(routeRow);
    specs.appendChild(safetyRow);
    body.appendChild(specs);

    const inspectBtn = el("button", "door-inspect-btn", "Inspect in topology");
    inspectBtn.type = "button";
    inspectBtn.addEventListener("click", () => {
      onInspectMode(mode.id);
      const sec = document.getElementById("topology");
      if (sec) sec.scrollIntoView({ behavior: reducedMotion ? "auto" : "smooth" });
    });

    interior.appendChild(top);
    interior.appendChild(body);
    interior.appendChild(inspectBtn);

    // Exterior swinging door leaf
    const leaf = el("button", "door-leaf");
    leaf.type = "button";
    leaf.dataset.tone = mode.tone;
    leaf.setAttribute("aria-expanded", "false");
    leaf.setAttribute("aria-label", `Open Door ${mode.index}: ${mode.doorLabel}`);

    const leafTop = el("div", "door-top");
    leafTop.appendChild(el("span", "", `Door ${mode.index}`));
    leafTop.appendChild(el("span", "", "Open"));

    const frame = el("div", "door-leaf-frame");
    const flutes = el("div", "door-flutes");
    flutes.setAttribute("aria-hidden", "true");
    for (let i = 0; i < 5; i += 1) {
      flutes.appendChild(el("span", "door-flute"));
    }
    const handle = el("span", "door-handle");
    handle.setAttribute("aria-hidden", "true");
    frame.appendChild(flutes);
    frame.appendChild(handle);

    const foot = el("div");
    foot.appendChild(el("p", "door-label", mode.doorLabel));
    const sub = el("div", "door-sub");
    sub.appendChild(el("span", "", mode.doorSub));
    sub.appendChild(el("span", "", "Swing"));
    foot.appendChild(sub);

    leaf.appendChild(leafTop);
    leaf.appendChild(frame);
    leaf.appendChild(foot);

    function setOpen(open) {
      bay.classList.toggle("is-open", open);
      leaf.setAttribute("aria-expanded", open ? "true" : "false");
      if (gsap && !reducedMotion) {
        gsap.to(leaf, {
          rotateY: open ? -108 : 0,
          duration: 0.72,
          ease: open ? "power3.out" : "power2.inOut",
        });
      } else {
        leaf.style.transform = open ? "rotateY(-108deg)" : "rotateY(0deg)";
      }
    }

    leaf.addEventListener("click", () => setOpen(true));
    closeBtn.addEventListener("click", () => {
      setOpen(false);
      leaf.focus();
    });

    bay.appendChild(interior);
    bay.appendChild(leaf);
    container.appendChild(bay);
    bayRefs.push({ setOpen });
  });

  if (openAllBtn) {
    openAllBtn.addEventListener("click", () => bayRefs.forEach((b) => b.setOpen(true)));
  }
  if (closeAllBtn) {
    closeAllBtn.addEventListener("click", () => bayRefs.forEach((b) => b.setOpen(false)));
  }
}

function initCopyButtons() {
  document.querySelectorAll(".copy-btn").forEach((btn) => {
    btn.addEventListener("click", async () => {
      const targetId = btn.dataset.copy;
      const source = targetId ? document.getElementById(targetId) : null;
      if (!source) return;
      const text = source.textContent || "";
      let ok = false;
      try {
        await navigator.clipboard.writeText(text);
        ok = true;
      } catch {
        ok = false;
      }
      const prev = btn.textContent;
      btn.textContent = ok ? "Copied" : "Select";
      window.setTimeout(() => {
        btn.textContent = prev || "Copy";
      }, 1500);
    });
  });
}

function initRevealMotion() {
  if (!gsap || !ScrollTrigger || reducedMotion) return;

  gsap.from(".hero-stagger", {
    y: 16,
    duration: 0.6,
    stagger: 0.08,
    ease: "power2.out",
    clearProps: "transform",
  });

  document.querySelectorAll(".reveal-band").forEach((band) => {
    const targets = band.querySelectorAll(".section-header, .metrics-ledger, .arch-cell, .step-row");
    if (!targets.length) return;
    gsap.from(targets, {
      y: 14,
      duration: 0.5,
      stagger: 0.05,
      ease: "power2.out",
      clearProps: "transform",
      scrollTrigger: {
        trigger: band,
        start: "top 90%",
        once: true,
      },
    });
  });
}

initTheme();
initScrollRail();
const heroCanvas = document.getElementById("hero-canvas");
const sceneToggle = document.getElementById("scene-toggle");
if (heroCanvas) {
  const can3D =
    !window.matchMedia("(prefers-reduced-motion: reduce)").matches &&
    window.matchMedia("(hover: hover) and (pointer: fine)").matches &&
    !window.matchMedia("(max-width: 900px)").matches &&
    !(navigator.connection && navigator.connection.saveData) &&
    !(typeof navigator.deviceMemory === "number" && navigator.deviceMemory <= 4);
  if (can3D) {
    const load = () =>
      import("./scene3d.js")
        .then((mod) => mod.initHeroScene(heroCanvas, sceneToggle))
        .catch(() => {
          if (sceneToggle) sceneToggle.hidden = true;
          heroCanvas.parentElement?.classList.add("is-lite-hero");
        });
    if ("requestIdleCallback" in window) window.requestIdleCallback(load, { timeout: 1400 });
    else window.setTimeout(load, 200);
  } else {
    heroCanvas.hidden = true;
    if (sceneToggle) sceneToggle.hidden = true;
    heroCanvas.parentElement?.classList.add("is-lite-hero");
  }
}
const selectMode = initTopology();
initModeDoors(selectMode);
initCopyButtons();
initRevealMotion();
