/**
 * KuroX Official Web Client Script
 * Direct Browser Downloads, GitHub API Star Tracker, OS Detection, and SEO interactions
 */

const GITHUB_REPO = 'Zcross091/KuroX';
const FALLBACK_VERSION = 'v2.1.25+1';

// Direct GitHub release asset mappings
const RELEASE_ASSETS = {
  'android-universal': {
    name: 'KuroX-v2.1.25+1-android-universal.apk',
    os: 'Android (Universal & TV)',
    size: '85.4 MB',
    desc: 'Compatible with all Android phones, tablets, TV sticks, and Android TV.'
  },
  'android-arm64': {
    name: 'KuroX-v2.1.25+1-android-arm64-v8a.apk',
    os: 'Android (64-bit Phones)',
    size: '33.7 MB',
    desc: 'Optimized high-speed build for modern Android smartphones.'
  },
  'android-armv7': {
    name: 'KuroX-v2.1.25+1-android-armeabi-v7a.apk',
    os: 'Android (32-bit Legacy)',
    size: '32.8 MB',
    desc: 'For older 32-bit smartphones and legacy tablets.'
  },
  'android-x86': {
    name: 'KuroX-v2.1.25+1-android-x86_64.apk',
    os: 'Android (x86_64)',
    size: '35.3 MB',
    desc: 'For Chromebooks, Android x86 PCs, and desktop emulators.'
  },
  'windows-setup': {
    name: 'KuroX-v2.1.25+1-windows-setup.exe',
    os: 'Windows (Setup Installer)',
    size: '35.9 MB',
    desc: 'Recommended. Full installer with start menu, desktop shortcut & Discord RPC.'
  },
  'windows-portable': {
    name: 'KuroX-v2.1.25+1-windows-portable.zip',
    os: 'Windows (Portable ZIP)',
    size: '46.0 MB',
    desc: 'Standalone executable. Extract and run without installation.'
  },
  'linux-tar': {
    name: 'KuroX-v2.1.25+1-linux-x86_64.tar.gz',
    os: 'Linux (tar.gz)',
    size: '93.4 MB',
    desc: 'Universal Linux standalone package for Arch, Ubuntu, Fedora, Debian.'
  },
  'linux-zip': {
    name: 'KuroX-v2.1.25+1-linux-x86_64.zip',
    os: 'Linux (zip)',
    size: '93.4 MB',
    desc: 'Standard compressed standalone zip bundle for Linux desktops.'
  },
  'macos-zip': {
    name: 'KuroX-v2.1.25+1-macos-universal.zip',
    os: 'macOS (Universal)',
    size: '67.0 MB',
    desc: 'Universal macOS package for Apple Silicon and Intel Macs.'
  },
  'ios-ipa': {
    name: 'KuroX-v2.1.25+1-ios-unsigned.ipa',
    os: 'iOS (Sideload IPA)',
    size: '36.0 MB',
    desc: 'Lightweight IPA for iPhone and iPad via AltStore, Sideloadly, or TrollStore.'
  }
};

let currentTag = FALLBACK_VERSION;

// Initialize on DOM load
document.addEventListener('DOMContentLoaded', () => {
  fetchGitHubMetadata();
  initOsDetection();
  initFaqAccordion();
  initMotionCanvas();
  initOpxyDeckShowcase();
  initScrollReveal();
});

/**
 * Fetch GitHub Repository Stars and latest release tag
 */
async function fetchGitHubMetadata() {
  try {
    // 1. Fetch Stars
    const repoRes = await fetch(`https://api.github.com/repos/${GITHUB_REPO}`);
    if (repoRes.ok) {
      const repoData = await repoRes.json();
      const stars = repoData.stargazers_count;
      if (typeof stars === 'number') {
        document.querySelectorAll('.github-star-count').forEach(el => {
          el.textContent = stars.toLocaleString();
        });
      }
    } else if (repoRes.status === 403 || repoRes.status === 429) {
      // GitHub API rate-limited: hide the count pill instead of leaving "...".
      document.querySelectorAll('.github-star-count').forEach(el => {
        el.remove();
      });
    }
  } catch (e) {
    console.warn('GitHub star fetch fallback:', e);
    document.querySelectorAll('.github-star-count').forEach(el => {
      el.remove();
    });
  }

  try {
    // 2. Fetch Latest Release Tag
    const relRes = await fetch(`https://api.github.com/repos/${GITHUB_REPO}/releases/latest`);
    if (relRes.ok) {
      const relData = await relRes.json();
      if (relData.tag_name) {
        currentTag = relData.tag_name;
        document.querySelectorAll('.current-version-tag').forEach(el => {
          el.textContent = currentTag;
        });
      }
    }
  } catch (e) {
    console.warn('GitHub release tag fetch fallback:', e);
  }

  try {
    // 3. Fetch Total Downloads across all releases
    const releasesRes = await fetch(`https://api.github.com/repos/${GITHUB_REPO}/releases?per_page=20`);
    if (releasesRes.ok) {
      const releasesData = await releasesRes.json();
      if (Array.isArray(releasesData)) {
        let totalDownloads = 0;
        releasesData.forEach(rel => {
          (rel.assets || []).forEach(a => {
            totalDownloads += (a.download_count || 0);
          });
        });
        if (totalDownloads > 0) {
          document.querySelectorAll('.total-downloads-count').forEach(el => {
            el.textContent = totalDownloads >= 100 ? `${totalDownloads}+` : `${totalDownloads}`;
          });
        }
      }
    }
  } catch (e) {
    console.warn('GitHub downloads count fetch fallback:', e);
  }
}

/**
 * Detect User OS and highlight recommended options
 */
function initOsDetection() {
  const userAgent = window.navigator.userAgent.toLowerCase();
  let detectedOs = 'android'; // default
  let osName = 'Android';

  const isIOS = /iphone|ipad|ipod/.test(userAgent) || 
    (window.navigator.platform === 'MacIntel' && window.navigator.maxTouchPoints > 1);

  if (isIOS) {
    detectedOs = 'ios';
    osName = 'iOS / iPadOS';
  } else if (/macintosh|mac os x/.test(userAgent)) {
    detectedOs = 'macos';
    osName = 'macOS';
  } else if (userAgent.indexOf('win') !== -1) {
    detectedOs = 'windows';
    osName = 'Windows';
  } else if (userAgent.indexOf('linux') !== -1 && userAgent.indexOf('android') === -1) {
    detectedOs = 'linux';
    osName = 'Linux';
  } else if (userAgent.indexOf('android') !== -1) {
    detectedOs = 'android';
    osName = 'Android';
  }

  // Update OS detection banner if present
  const banner = document.getElementById('detected-os-badge');
  if (banner) {
    banner.innerHTML = `<span class="badge-pulse"></span> Detected OS: <strong>${osName}</strong>. Recommended download is highlighted below!`;
  }

  // Switch tab on download page if tab switcher is present
  switchTab(detectedOs);
}

/**
 * Switch tabs on Download page
 */
function switchTab(osKey) {
  const tabBtns = document.querySelectorAll('.tab-btn');
  const panels = document.querySelectorAll('.download-platform-panel');

  if (!tabBtns.length || !panels.length) return;

  tabBtns.forEach(btn => {
    if (btn.dataset.os === osKey) {
      btn.classList.add('active');
    } else {
      btn.classList.remove('active');
    }
  });

  panels.forEach(panel => {
    if (panel.id === `panel-${osKey}`) {
      panel.classList.add('active');
    } else {
      panel.classList.remove('active');
    }
  });
}

/**
 * Direct Browser Download Trigger:
 * Downloads the binary file directly right in the browser WITHOUT opening the GitHub release page!
 */
function triggerDirectDownload(assetKey) {
  const asset = RELEASE_ASSETS[assetKey];
  if (!asset) return;

  // Substitute current release tag dynamically if tag was updated from GitHub API
  const fileName = asset.name.replace(/v\d+\.\d+\.\d+(-[a-zA-Z0-9]+)?/g, currentTag);

  // Compute direct release URL
  // Format: https://github.com/{owner}/{repo}/releases/download/{tag}/{filename}
  const directUrl = `https://github.com/${GITHUB_REPO}/releases/download/${currentTag}/${fileName}`;

  // 1. Show Toast Feedback
  showDownloadToast(fileName, asset.size, asset.os);

  // 2. Trigger instant silent download
  const link = document.createElement('a');
  link.href = directUrl;
  link.setAttribute('download', fileName);
  link.setAttribute('rel', 'noopener noreferrer');
  link.style.display = 'none';
  document.body.appendChild(link);
  link.click();
  setTimeout(() => {
    document.body.removeChild(link);
  }, 1000);

  // 3. Record privacy-friendly download event in GoatCounter
  try {
    if (window.goatcounter && typeof window.goatcounter.count === 'function') {
      window.goatcounter.count({
        path: 'download-' + assetKey,
        title: 'Download ' + (asset.os || assetKey),
        event: true
      });
    }
  } catch (e) {
    // Non-blocking telemetry
  }
}

/**
 * Display toast confirmation when download is initiated
 */
function showDownloadToast(fileName, fileSize, osType) {
  let toast = document.getElementById('download-toast');
  if (!toast) {
    toast = document.createElement('div');
    toast.id = 'download-toast';
    toast.className = 'download-toast';
    document.body.appendChild(toast);
  }

  toast.innerHTML = `
    <div class="toast-header">
      <div class="toast-title">
        <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5"><path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><polyline points="7 10 12 15 17 10"/><line x1="12" y1="15" x2="12" y2="3"/></svg>
        Download Started!
      </div>
      <button class="toast-close" aria-label="Close download notification" onclick="closeDownloadToast()">✕</button>
    </div>
    <div class="toast-desc">
      Downloading <strong>${fileName}</strong> (${fileSize}) for ${osType}.<br>
      <span style="color: rgba(247, 243, 236, 0.75); font-size: 0.8rem;">Your browser is downloading this file directly from the secure KuroX release pipeline.</span>
    </div>
  `;

  toast.classList.add('show');
  clearTimeout(window._toastTimeout);
  window._toastTimeout = setTimeout(() => {
    closeDownloadToast();
  }, 7000);
}

function closeDownloadToast() {
  const toast = document.getElementById('download-toast');
  if (toast) toast.classList.remove('show');
}

/**
 * FAQ Accordion handler
 */
function initFaqAccordion() {
  document.querySelectorAll('.faq-question').forEach(button => {
    button.addEventListener('click', () => {
      const item = button.parentElement;
      const isActive = item.classList.contains('active');

      document.querySelectorAll('.faq-item').forEach(other => other.classList.remove('active'));

      if (!isActive) {
        item.classList.add('active');
      }
    });
  });
}

/**
 * Three.js motion canvas — ambient motion behind page content
 */
function initMotionCanvas() {
  const canvas = document.getElementById('motion-canvas');
  if (!canvas) return;

  const scene = new THREE.Scene();
  const camera = new THREE.PerspectiveCamera(75, window.innerWidth / window.innerHeight, 0.1, 1000);
  const renderer = new THREE.WebGLRenderer({ canvas, alpha: true, antialias: true });
  renderer.setSize(window.innerWidth, window.innerHeight);
  renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));

  // Ambient floaters: soft orbs drifting through the beige field
  const group = new THREE.Group();
  scene.add(group);

  const orbCount = 14;
  const orbs = [];
  const geometry = new THREE.SphereGeometry(1, 16, 16);

  for (let i = 0; i < orbCount; i++) {
    const material = new THREE.MeshStandardMaterial({
      color: i % 3 === 0 ? 0xd97706 : i % 3 === 1 ? 0x7f1d1d : 0x2d231e,
      transparent: true,
      opacity: 0.06,
    });
    const orb = new THREE.Mesh(geometry, material);
    orb.position.set(
      (Math.random() - 0.5) * 20,
      (Math.random() - 0.5) * 14,
      (Math.random() - 0.5) * 20
    );
    orb.scale.setScalar(0.4 + Math.random() * 0.8);
    orbs.push({
      mesh: orb,
      vx: (Math.random() - 0.5) * 0.03,
      vy: (Math.random() - 0.5) * 0.03,
      vx2: (Math.random() - 0.5) * 0.02,
      vy2: (Math.random() - 0.5) * 0.02,
      bob: Math.random() * Math.PI * 2,
    });
    group.add(orb);
  }

  const ambientLight = new THREE.AmbientLight(0xffffff, 0.6);
  scene.add(ambientLight);

  const pointLight = new THREE.PointLight(0xd97706, 1, 20);
  pointLight.position.set(5, 5, 5);
  scene.add(pointLight);

  camera.position.z = 12;

  window.addEventListener('resize', () => {
    camera.aspect = window.innerWidth / window.innerHeight;
    camera.updateProjectionMatrix();
    renderer.setSize(window.innerWidth, window.innerHeight);
  });

  let time = 0;
  function animate() {
    requestAnimationFrame(animate);
    time += 0.01;

    group.rotation.y += 0.004;
    group.rotation.x = Math.sin(time * 0.3) * 0.05;

    orbs.forEach(o => {
      o.mesh.position.x += o.vx;
      o.mesh.position.y += o.vy;
      o.mesh.position.z += Math.sin(time + o.bob) * 0.008;
      if (Math.abs(o.mesh.position.x) > 10) o.vx *= -1;
      if (Math.abs(o.mesh.position.y) > 7) o.vy *= -1;
      o.mesh.rotation.x += o.vx2;
      o.mesh.rotation.y += o.vy2;
    });

    renderer.render(scene, camera);
  }

  animate();
}

/**
 * Scroll reveal for module cards and section content
 */
function initScrollReveal() {
  const observer = new IntersectionObserver((entries) => {
    entries.forEach(entry => {
      if (entry.isIntersecting) {
        entry.target.classList.add('reveal-visible');
        observer.unobserve(entry.target);
      }
    });
  }, { threshold: 0.12 });

  document.querySelectorAll('.reveal').forEach(el => observer.observe(el));
}

/**
 * OP-XY Inspired Interactive 3D KuroX Hardware Showcase
 * Combines a stepped studio light-band GLSL shader backdrop, floating dust,
 * and an interactive procedural 3D anodized-aluminum KuroX media deck.
 */
function initOpxyDeckShowcase() {
  const stage = document.getElementById('opxy-stage');
  const canvas = document.getElementById('opxy-canvas');
  if (!stage || !canvas || typeof THREE === 'undefined') return;

  const prefersReducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  const isMobile = window.innerWidth < 768;

  const MODES = [
    { label: '01 // NATIVE HLS ENGINE', line1: '1080P • 1.2s START', line2: 'ZERO WEBVIEW LAG', accent: '#D97706' },
    { label: '02 // P2P SWARM SYNC', line1: '12-WORD MNEMONIC', line2: 'E2E ENCRYPTED SYNC', accent: '#F59E0B' },
    { label: '03 // BIOMETRIC VAULT', line1: 'HARDWARE KEYSTORE', line2: 'PIN & FINGERPRINT', accent: '#EF4444' },
    { label: '04 // TRIPLE TRACKERS', line1: 'ANILIST • MAL • SIMKL', line2: 'AUTO SCROBBLE LIVE', accent: '#FB923C' },
  ];

  let activeMode = 0;
  let isVisible = true;
  let animFrameId = null;

  const scene = new THREE.Scene();
  const camera = new THREE.PerspectiveCamera(36, stage.clientWidth / stage.clientHeight, 0.1, 100);
  camera.position.set(0.35, 2.35, 6.2);
  camera.lookAt(0, -0.05, 0);

  const renderer = new THREE.WebGLRenderer({ canvas, alpha: true, antialias: true, powerPreference: 'high-performance' });
  renderer.setSize(stage.clientWidth, stage.clientHeight, false);
  renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, isMobile ? 1.5 : 2));
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = 1.15;

  // 1. Stepped Studio Light-Bands GLSL Shader Backdrop (OP-XY signature)
  const backdropUniforms = {
    uTime: { value: 0 },
    uMouse: { value: new THREE.Vector2(0, 0) },
    uResolution: { value: new THREE.Vector2(stage.clientWidth, stage.clientHeight) },
    uAccent: { value: new THREE.Color(MODES[0].accent) },
  };

  const backdropMat = new THREE.ShaderMaterial({
    uniforms: backdropUniforms,
    depthWrite: false,
    vertexShader: `
      varying vec2 vUv;
      void main() {
        vUv = uv;
        gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
      }
    `,
    fragmentShader: `
      uniform float uTime;
      uniform vec2 uMouse;
      uniform vec3 uAccent;
      varying vec2 vUv;

      void main() {
        float bands = 14.0;
        float shiftedX = vUv.x + uMouse.x * 0.03 + sin(uTime * 0.25) * 0.01;
        float stepIndex = floor(shiftedX * bands) / bands;
        float grad = smoothstep(0.92, 0.05, stepIndex);
        vec3 warmStone = vec3(0.76, 0.74, 0.70);
        vec3 obsidian = vec3(0.055, 0.055, 0.065);
        vec3 col = mix(obsidian, warmStone, pow(grad, 1.45) * 0.85);
        float verticalFade = smoothstep(0.0, 0.45, vUv.y) * smoothstep(1.0, 0.25, vUv.y);
        col = mix(obsidian, col, 0.35 + 0.65 * verticalFade);
        float glow = exp(-length(vUv - vec2(0.5 + uMouse.x * 0.1, 0.55)) * 2.6);
        col += uAccent * glow * 0.06;
        gl_FragColor = vec4(col, 1.0);
      }
    `,
  });

  const backdrop = new THREE.Mesh(new THREE.PlaneGeometry(18, 10), backdropMat);
  backdrop.position.set(0, 0.4, -3.5);
  scene.add(backdrop);

  // 2. Studio Dust Particles
  const dustCount = isMobile ? 45 : 90;
  const dustPos = new Float32Array(dustCount * 3);
  for (let i = 0; i < dustCount; i++) {
    dustPos[i * 3] = (Math.random() - 0.5) * 11;
    dustPos[i * 3 + 1] = (Math.random() - 0.5) * 5.5;
    dustPos[i * 3 + 2] = (Math.random() - 0.5) * 4;
  }
  const dustGeo = new THREE.BufferGeometry();
  dustGeo.setAttribute('position', new THREE.BufferAttribute(dustPos, 3));
  const dustMat = new THREE.PointsMaterial({
    color: 0xf5f0e8,
    size: 0.028,
    transparent: true,
    opacity: 0.45,
  });
  const dust = new THREE.Points(dustGeo, dustMat);
  scene.add(dust);

  // 3. Procedural 3D KuroX Hardware Deck
  const deckGroup = new THREE.Group();
  deckGroup.rotation.set(0.32, -0.22, 0.04);
  deckGroup.position.set(0, 0.1, 0);
  scene.add(deckGroup);

  const chassisMat = new THREE.MeshStandardMaterial({
    color: 0x17171a,
    metalness: 0.72,
    roughness: 0.36,
  });
  const chassis = new THREE.Mesh(new THREE.BoxGeometry(4.6, 0.28, 2.05), chassisMat);
  deckGroup.add(chassis);

  // Subtle metallic trim plate
  const trimMat = new THREE.MeshStandardMaterial({
    color: 0x242429,
    metalness: 0.8,
    roughness: 0.28,
  });
  const topPlate = new THREE.Mesh(new THREE.BoxGeometry(4.46, 0.03, 1.92), trimMat);
  topPlate.position.y = 0.145;
  deckGroup.add(topPlate);

  // Speaker grille dots (top-left)
  const grilleMat = new THREE.MeshStandardMaterial({ color: 0x0b0b0d, roughness: 0.9 });
  const dotGeo = new THREE.CylinderGeometry(0.016, 0.016, 0.02, 8);
  for (let gx = 0; gx < 6; gx++) {
    for (let gz = 0; gz < 4; gz++) {
      const dot = new THREE.Mesh(dotGeo, grilleMat);
      dot.position.set(-1.95 + gx * 0.075, 0.16, -0.78 + gz * 0.075);
      deckGroup.add(dot);
    }
  }

  // Live OLED Display CanvasTexture
  const oledCanvas = document.createElement('canvas');
  oledCanvas.width = 512;
  oledCanvas.height = 192;
  const oledCtx = oledCanvas.getContext('2d');
  const oledTex = new THREE.CanvasTexture(oledCanvas);
  oledTex.minFilter = THREE.LinearFilter;

  const oledMat = new THREE.MeshBasicMaterial({ map: oledTex });
  const oledScreen = new THREE.Mesh(new THREE.PlaneGeometry(1.18, 0.42), oledMat);
  oledScreen.rotation.x = -Math.PI / 2;
  oledScreen.position.set(-0.62, 0.165, -0.62);
  deckGroup.add(oledScreen);

  function drawOled(t) {
    if (!oledCtx) return;
    const mode = MODES[activeMode];
    oledCtx.fillStyle = '#09090b';
    oledCtx.fillRect(0, 0, 512, 192);

    oledCtx.strokeStyle = 'rgba(255,255,255,0.14)';
    oledCtx.lineWidth = 2;
    oledCtx.strokeRect(4, 4, 504, 184);

    oledCtx.fillStyle = mode.accent;
    oledCtx.font = 'bold 20px "JetBrains Mono", monospace';
    oledCtx.fillText(mode.label, 22, 38);

    oledCtx.fillStyle = '#f8f7f4';
    oledCtx.font = 'bold 28px "JetBrains Mono", monospace';
    oledCtx.fillText(mode.line1, 22, 82);

    oledCtx.fillStyle = '#a1a1aa';
    oledCtx.font = '18px "JetBrains Mono", monospace';
    oledCtx.fillText(mode.line2, 22, 114);

    // Animated sequencer / bitrate bars
    const barCount = 24;
    for (let i = 0; i < barCount; i++) {
      const h = prefersReducedMotion
        ? 18
        : 10 + Math.abs(Math.sin(t * 2.8 + i * 0.55 + activeMode)) * 34;
      oledCtx.fillStyle = i % 4 === 0 ? mode.accent : 'rgba(248,247,244,0.75)';
      oledCtx.fillRect(22 + i * 19.5, 170 - h, 12, h);
    }
    oledTex.needsUpdate = true;
  }
  drawOled(0);

  // 4 Graded Tactile Rotary Encoders (OP-XY style)
  const encoderColors = [0x2a2a2e, 0x52525b, 0xa1a1aa, 0xf4f4f5];
  const encoders = [];
  const knobGeo = new THREE.CylinderGeometry(0.11, 0.115, 0.24, 24);
  const capGeo = new THREE.CylinderGeometry(0.105, 0.105, 0.04, 24);
  const encoderPositions = [0.22, 0.64, 1.06, 1.48];

  encoderPositions.forEach((xPos, idx) => {
    const encGroup = new THREE.Group();
    encGroup.position.set(xPos, 0.28, -0.62);

    const body = new THREE.Mesh(
      knobGeo,
      new THREE.MeshStandardMaterial({ color: 0x111113, metalness: 0.65, roughness: 0.35 })
    );
    const cap = new THREE.Mesh(
      capGeo,
      new THREE.MeshStandardMaterial({
        color: encoderColors[idx],
        metalness: 0.4,
        roughness: 0.28,
        emissive: idx === 3 ? 0xd97706 : 0x000000,
        emissiveIntensity: idx === 3 ? 0.25 : 0,
      })
    );
    cap.position.y = 0.12;
    encGroup.add(body, cap);
    deckGroup.add(encGroup);
    encoders.push(encGroup);
  });

  // Tactile Key Matrix + Glowing Status LEDs
  const keyGeo = new THREE.CylinderGeometry(0.088, 0.095, 0.06, 20);
  const ledGeo = new THREE.SphereGeometry(0.018, 10, 10);
  const modeLeds = [];

  for (let row = 0; row < 3; row++) {
    for (let col = 0; col < 14; col++) {
      const isAccentKey = row === 1 && col >= 8 && col <= 11;
      const keyColor = isAccentKey ? 0x9ca3af : (row === 0 && col === 0 ? 0xd97706 : 0x1e1e22);
      const keyMat = new THREE.MeshStandardMaterial({
        color: keyColor,
        metalness: 0.45,
        roughness: 0.4,
      });
      const key = new THREE.Mesh(keyGeo, keyMat);
      key.position.set(-1.9 + col * 0.29, 0.175, -0.15 + row * 0.38);
      deckGroup.add(key);

      if (row === 0 && col < 4) {
        const ledMat = new THREE.MeshBasicMaterial({
          color: col === 0 ? 0xd97706 : 0x3f3f46,
        });
        const led = new THREE.Mesh(ledGeo, ledMat);
        led.position.set(-1.9 + col * 0.29, 0.21, -0.27);
        deckGroup.add(led);
        modeLeds.push(ledMat);
      }
    }
  }

  // Studio Lighting
  scene.add(new THREE.AmbientLight(0xffffff, 0.55));
  const keyLight = new THREE.DirectionalLight(0xfff5e6, 2.2);
  keyLight.position.set(-4, 6, 4);
  scene.add(keyLight);

  const rimLight = new THREE.DirectionalLight(0xd97706, 1.1);
  rimLight.position.set(5, 2.5, -3);
  scene.add(rimLight);

  const fillLight = new THREE.PointLight(0xffffff, 0.9, 14);
  fillLight.position.set(0, 3, 4);
  scene.add(fillLight);

  // Pointer Parallax
  const targetPointer = { x: 0, y: 0 };
  const currentPointer = { x: 0, y: 0 };

  function onPointerMove(e) {
    if (prefersReducedMotion) return;
    const rect = stage.getBoundingClientRect();
    targetPointer.x = ((e.clientX - rect.left) / rect.width - 0.5) * 2;
    targetPointer.y = ((e.clientY - rect.top) / rect.height - 0.5) * 2;
  }
  stage.addEventListener('pointermove', onPointerMove);

  // Mode buttons interaction
  const modeButtons = stage.querySelectorAll('.opxy-mode-btn');
  modeButtons.forEach(btn => {
    btn.addEventListener('click', () => {
      const idx = Number(btn.getAttribute('data-mode') || 0);
      activeMode = idx;
      modeButtons.forEach(b => b.classList.remove('active'));
      btn.classList.add('active');
      backdropUniforms.uAccent.value.set(MODES[idx].accent);
      modeLeds.forEach((mat, lIdx) => {
        mat.color.setHex(lIdx === idx ? 0xd97706 : 0x3f3f46);
      });
      drawOled(backdropUniforms.uTime.value);
    });
  });

  // ResizeObserver
  const resizeObserver = new ResizeObserver(() => {
    const w = stage.clientWidth;
    const h = stage.clientHeight;
    if (!w || !h) return;
    camera.aspect = w / h;
    camera.updateProjectionMatrix();
    renderer.setSize(w, h, false);
    backdropUniforms.uResolution.value.set(w, h);
  });
  resizeObserver.observe(stage);

  // Pause when off-screen or tab hidden
  const intersectionObserver = new IntersectionObserver(entries => {
    isVisible = entries[0].isIntersecting;
  }, { threshold: 0.05 });
  intersectionObserver.observe(stage);

  let lastOledUpdate = 0;
  const clock = new THREE.Clock();

  function renderLoop() {
    animFrameId = requestAnimationFrame(renderLoop);
    if (!isVisible || document.hidden) return;

    const dt = Math.min(clock.getDelta(), 0.05);
    const elapsed = clock.elapsedTime;

    if (!prefersReducedMotion) {
      backdropUniforms.uTime.value = elapsed;
      currentPointer.x += (targetPointer.x - currentPointer.x) * 0.07;
      currentPointer.y += (targetPointer.y - currentPointer.y) * 0.07;
      backdropUniforms.uMouse.value.set(currentPointer.x, currentPointer.y);

      const modeTiltOffset = (activeMode - 1.5) * 0.04;
      deckGroup.rotation.y = -0.22 + currentPointer.x * 0.16 + modeTiltOffset;
      deckGroup.rotation.x = 0.32 + currentPointer.y * 0.10;
      deckGroup.position.y = 0.1 + Math.sin(elapsed * 1.1) * 0.035;

      encoders.forEach((enc, idx) => {
        enc.rotation.y += dt * (idx === activeMode ? 0.9 : 0.15);
      });

      dust.rotation.y += dt * 0.025;

      if (elapsed - lastOledUpdate > 0.08) {
        drawOled(elapsed);
        lastOledUpdate = elapsed;
      }
    }

    renderer.render(scene, camera);
  }

  renderLoop();
}
