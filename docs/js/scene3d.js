/**
 * Full-viewport 3D architectural backdrop for MacLink Hotspot.
 * Receding monolith portal frames + sculpted raster horizon terrain
 * with warm burnished brass (#C29547 / #8C6725) edge highlights.
 *
 * Uses vendored local Three.js (zero external CDN scripts).
 * Honors prefers-reduced-motion, manual Pause 3D toggle, and pauses off-screen.
 */
import * as THREE from "../vendor/three.module.min.js";

function paletteForTheme() {
  const isLight =
    document.documentElement.dataset.theme === "light" ||
    (!document.documentElement.dataset.theme &&
      window.matchMedia("(prefers-color-scheme: light)").matches);
  return isLight
    ? { fog: 0xece7dc, wire: 0x9c9281, monolith: 0xd3cbb9, accent: 0x8c6725, sage: 0x4c624a }
    : { fog: 0x11110e, wire: 0x3b382e, monolith: 0x1d1c17, accent: 0xc29547, sage: 0x7f8f7d };
}

export function initHeroScene(canvas, toggleBtn) {
  if (!canvas) return null;

  const reducedQuery = window.matchMedia("(prefers-reduced-motion: reduce)");
  let paused = reducedQuery.matches;
  let visible = true;
  let rafId = 0;

  let renderer;
  try {
    renderer = new THREE.WebGLRenderer({
      canvas,
      antialias: true,
      alpha: true,
      powerPreference: "low-power",
    });
  } catch {
    if (toggleBtn) toggleBtn.hidden = true;
    return null;
  }

  renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 1.75));

  const scene = new THREE.Scene();
  const colors = paletteForTheme();
  scene.fog = new THREE.Fog(colors.fog, 8, 28);

  const camera = new THREE.PerspectiveCamera(42, 1, 0.1, 60);
  camera.position.set(0, 1.9, 10.6);

  const group = new THREE.Group();
  scene.add(group);

  // Sculpted raster wire horizon plane
  const terrainGeo = new THREE.PlaneGeometry(36, 26, 48, 30);
  terrainGeo.rotateX(-Math.PI / 2);
  const posAttr = terrainGeo.attributes.position;
  const baseY = new Float32Array(posAttr.count);
  for (let i = 0; i < posAttr.count; i += 1) {
    const x = posAttr.getX(i);
    const z = posAttr.getZ(i);
    const valley = Math.min(1, Math.abs(x) / 6.2);
    const ridge = (Math.sin(x * 0.44) * 0.52 + Math.cos(z * 0.38) * 0.34) * valley;
    posAttr.setY(i, ridge - 1.4);
    baseY[i] = posAttr.getY(i);
  }
  const terrainMat = new THREE.MeshBasicMaterial({
    color: colors.wire,
    wireframe: true,
    transparent: true,
    opacity: 0.42,
  });
  const terrain = new THREE.Mesh(terrainGeo, terrainMat);
  terrain.position.z = -3.8;
  group.add(terrain);

  // Receding monolith portal frames (five portals representing five link modes)
  const portalGroup = new THREE.Group();
  const edgeMat = new THREE.LineBasicMaterial({
    color: colors.accent,
    transparent: true,
    opacity: 0.56,
  });
  const frameMat = new THREE.MeshBasicMaterial({
    color: colors.monolith,
    transparent: true,
    opacity: 0.62,
  });

  const portalCount = 5;
  const portalMeshes = [];
  for (let i = 0; i < portalCount; i += 1) {
    const portal = new THREE.Group();
    const w = 5.6 - i * 0.38;
    const h = 4.7 - i * 0.28;
    const depth = 0.16;

    const leftPillar = new THREE.Mesh(new THREE.BoxGeometry(0.24, h, depth), frameMat);
    leftPillar.position.set(-w / 2, h / 2 - 1.4, 0);
    const rightPillar = new THREE.Mesh(new THREE.BoxGeometry(0.24, h, depth), frameMat);
    rightPillar.position.set(w / 2, h / 2 - 1.4, 0);
    const lintel = new THREE.Mesh(new THREE.BoxGeometry(w + 0.5, 0.22, depth + 0.04), frameMat);
    lintel.position.set(0, h - 1.4, 0);

    const outlinePts = [
      new THREE.Vector3(-w / 2, -1.4, 0.12),
      new THREE.Vector3(-w / 2, h - 1.4, 0.12),
      new THREE.Vector3(w / 2, h - 1.4, 0.12),
      new THREE.Vector3(w / 2, -1.4, 0.12),
    ];
    const outlineGeo = new THREE.BufferGeometry().setFromPoints(outlinePts);
    const outline = new THREE.Line(outlineGeo, edgeMat);

    portal.add(leftPillar, rightPillar, lintel, outline);
    portal.position.z = 1.8 - i * 3.35;
    portal.position.x = 1.7;
    portalGroup.add(portal);
    portalMeshes.push(portal);
  }
  group.add(portalGroup);

  // Axis beam cutting through the five monolith portals (represents AWDL / USB link spine)
  const spineGeo = new THREE.BoxGeometry(0.035, 0.035, 16.5);
  const spineMat = new THREE.MeshBasicMaterial({
    color: colors.sage,
    transparent: true,
    opacity: 0.72,
  });
  const spine = new THREE.Mesh(spineGeo, spineMat);
  spine.position.set(1.7, 0.65, -5.0);
  group.add(spine);

  // Distant vertical brass slit marker
  const slitGeo = new THREE.BoxGeometry(0.055, 3.1, 0.055);
  const slitMat = new THREE.MeshBasicMaterial({ color: colors.accent });
  const slit = new THREE.Mesh(slitGeo, slitMat);
  slit.position.set(1.7, 0.85, -12.6);
  group.add(slit);

  let pointerX = 0;
  let pointerY = 0;
  let targetScroll = 0;

  function resize() {
    const rect = canvas.parentElement.getBoundingClientRect();
    const width = Math.max(1, Math.floor(rect.width));
    const height = Math.max(1, Math.floor(rect.height));
    renderer.setSize(width, height, false);
    camera.aspect = width / height;
    camera.updateProjectionMatrix();
    renderFrame(clockTime);
  }

  function applyThemeColors() {
    const next = paletteForTheme();
    scene.fog.color.setHex(next.fog);
    terrainMat.color.setHex(next.wire);
    frameMat.color.setHex(next.monolith);
    edgeMat.color.setHex(next.accent);
    slitMat.color.setHex(next.accent);
    spineMat.color.setHex(next.sage);
    renderFrame(clockTime);
  }

  let clockTime = 0;
  let lastTimestamp = 0;

  function renderFrame(elapsed) {
    if (!paused) {
      const attrs = terrainGeo.attributes.position;
      for (let i = 0; i < attrs.count; i += 1) {
        const x = attrs.getX(i);
        const z = attrs.getZ(i);
        const wave = Math.sin(z * 0.4 + elapsed * 0.72) * 0.14 * Math.min(1, Math.abs(x) / 5.4);
        attrs.setY(i, baseY[i] + wave);
      }
      attrs.needsUpdate = true;
    }

    camera.position.x += (pointerX * 0.6 - camera.position.x) * 0.06;
    camera.position.y += (1.9 - pointerY * 0.25 + targetScroll * 0.85 - camera.position.y) * 0.06;
    camera.position.z += (10.6 - targetScroll * 3.0 - camera.position.z) * 0.06;
    camera.lookAt(0.95, 0.35 - targetScroll * 0.38, -7.8);

    portalMeshes.forEach((portal, idx) => {
      portal.rotation.y = Math.sin(elapsed * 0.2 + idx * 0.42) * 0.024 + pointerX * 0.018;
    });

    renderer.render(scene, camera);
  }

  function tick(ts) {
    if (paused || !visible || document.hidden) {
      rafId = 0;
      return;
    }
    if (!lastTimestamp) lastTimestamp = ts;
    const dt = Math.min(0.05, (ts - lastTimestamp) / 1000);
    lastTimestamp = ts;
    clockTime += dt;
    renderFrame(clockTime);
    rafId = window.requestAnimationFrame(tick);
  }

  function startLoop() {
    if (!rafId && !paused && visible && !document.hidden) {
      lastTimestamp = 0;
      rafId = window.requestAnimationFrame(tick);
    }
  }

  function updateToggleLabel() {
    if (!toggleBtn) return;
    toggleBtn.textContent = paused ? "Resume 3D" : "Pause 3D";
    toggleBtn.setAttribute(
      "aria-label",
      paused ? "Resume 3D background motion" : "Pause 3D background motion"
    );
  }

  if (toggleBtn) {
    updateToggleLabel();
    toggleBtn.addEventListener("click", () => {
      paused = !paused;
      updateToggleLabel();
      if (paused) {
        if (rafId) {
          window.cancelAnimationFrame(rafId);
          rafId = 0;
        }
      } else {
        startLoop();
      }
    });
  }

  window.addEventListener(
    "pointermove",
    (ev) => {
      if (paused) return;
      pointerX = (ev.clientX / Math.max(1, window.innerWidth) - 0.5) * 2;
      pointerY = (ev.clientY / Math.max(1, window.innerHeight) - 0.5) * 2;
    },
    { passive: true }
  );

  window.addEventListener(
    "scroll",
    () => {
      const heroHeight = Math.max(1, canvas.parentElement.offsetHeight);
      targetScroll = Math.max(0, Math.min(1, window.scrollY / heroHeight));
      if (paused) renderFrame(clockTime);
    },
    { passive: true }
  );

  window.addEventListener("resize", resize);
  document.addEventListener("visibilitychange", () => {
    if (document.hidden && rafId) {
      window.cancelAnimationFrame(rafId);
      rafId = 0;
    } else {
      startLoop();
    }
  });

  if ("IntersectionObserver" in window) {
    const io = new IntersectionObserver(
      (entries) => {
        visible = entries.some((entry) => entry.isIntersecting);
        if (!visible && rafId) {
          window.cancelAnimationFrame(rafId);
          rafId = 0;
        } else {
          startLoop();
        }
      },
      { rootMargin: "120px" }
    );
    io.observe(canvas.parentElement);
  }

  const themeObserver = new MutationObserver(applyThemeColors);
  themeObserver.observe(document.documentElement, {
    attributes: true,
    attributeFilter: ["data-theme"],
  });

  resize();
  startLoop();

  return { applyThemeColors };
}
