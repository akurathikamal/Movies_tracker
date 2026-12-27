/* Bengaluru Cinema Tracker — Client-side logic & localStorage persistence */

(function () {
  "use strict";

  const STORAGE_KEY = "bengaluru_cinema_tracker_v1";
  const THEME_KEY = "bengaluru_cinema_theme_v1";

  const SINGLE_GROUPS = [
    "Central Bengaluru",
    "South Bengaluru",
    "West Bengaluru",
    "North Bengaluru",
    "East Bengaluru"
  ];

  const MULTIPLEX_GROUPS = [
    "PVR & INOX",
    "Cinépolis",
    "Other Multiplexes"
  ];

  const SPECIAL_FORMAT_RE = /(imax|4dx|mx4d|screenx|ice|dolby cinema|onyx|p\[xl\]|bigpix|macro xe|gold class|luxe|insignia|vip)/i;

  // =========================================================================
  // State & Persistence
  // =========================================================================
  function cloneDefaultTheatres() {
    return JSON.parse(JSON.stringify(window.DEFAULT_THEATRES || []));
  }

  function createEmptyState() {
    return {
      version: 1,
      theatres: cloneDefaultTheatres(),
      // screenId -> true
      seenScreens: {},
      // theatreId -> true (when user ticks a multi-screen theatre without selecting a screen)
      seenTheatresDirect: {},
      // Array of { id, theatreId, screenId, movie, date, rating, note, createdAt }
      logs: []
    };
  }

  function loadState() {
    try {
      const raw = localStorage.getItem(STORAGE_KEY);
      if (!raw) return createEmptyState();
      const parsed = JSON.parse(raw);
      if (!parsed || !Array.isArray(parsed.theatres)) return createEmptyState();
      return {
        version: 1,
        theatres: parsed.theatres,
        seenScreens: parsed.seenScreens && typeof parsed.seenScreens === "object" ? parsed.seenScreens : {},
        seenTheatresDirect: parsed.seenTheatresDirect && typeof parsed.seenTheatresDirect === "object" ? parsed.seenTheatresDirect : {},
        logs: Array.isArray(parsed.logs) ? parsed.logs : []
      };
    } catch (err) {
      console.warn("Could not read saved data from localStorage:", err);
      return createEmptyState();
    }
  }

  let state = loadState();
  let saveTimer = null;
  let lastSnapshot = null;

  // UI-only ephemeral state
  const ui = {
    view: "directory",
    search: "",
    category: "all",
    status: "all",
    group: "all",
    sort: "directory",
    diarySearch: "",
    expandedTheatres: new Set()
  };

  function persistState() {
    const indicator = document.getElementById("saveIndicator");
    const saveText = document.getElementById("saveText");
    if (indicator) indicator.classList.add("saving");
    if (saveText) saveText.textContent = "Saving...";

    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
      clearTimeout(saveTimer);
      saveTimer = setTimeout(() => {
        if (indicator) indicator.classList.remove("saving");
        if (saveText) saveText.textContent = "Saved locally";
      }, 280);
    } catch (err) {
      console.error("Failed to save to localStorage:", err);
      if (saveText) saveText.textContent = "Save failed";
      showToast("Browser storage is full or unavailable. Export a backup!", { warn: true });
    }
  }

  function snapshotForUndo() {
    lastSnapshot = JSON.stringify({
      seenScreens: state.seenScreens,
      seenTheatresDirect: state.seenTheatresDirect,
      logs: state.logs
    });
  }

  function restoreUndoSnapshot() {
    if (!lastSnapshot) return;
    try {
      const snap = JSON.parse(lastSnapshot);
      state.seenScreens = snap.seenScreens;
      state.seenTheatresDirect = snap.seenTheatresDirect;
      state.logs = snap.logs;
      lastSnapshot = null;
      persistState();
      renderAll();
      showToast("Undid last change.");
    } catch (err) {
      console.error("Undo failed:", err);
    }
  }

  // =========================================================================
  // Helpers
  // =========================================================================
  function esc(str) {
    return String(str ?? "")
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;")
      .replace(/'/g, "&#39;");
  }

  function slugify(str) {
    return String(str)
      .toLowerCase()
      .replace(/[^a-z0-9]+/g, "-")
      .replace(/^-|-$/g, "")
      .slice(0, 42) || "item";
  }

  function todayISO() {
    const d = new Date();
    const y = d.getFullYear();
    const m = String(d.getMonth() + 1).padStart(2, "0");
    const day = String(d.getDate()).padStart(2, "0");
    return `${y}-${m}-${day}`;
  }

  function formatDate(iso) {
    if (!iso) return "";
    const parts = iso.split("-");
    if (parts.length !== 3) return iso;
    const d = new Date(Number(parts[0]), Number(parts[1]) - 1, Number(parts[2]));
    return d.toLocaleDateString("en-IN", { day: "numeric", month: "short", year: "numeric" });
  }

  function getTheatreStats(t) {
    const total = t.screens.length;
    let seenCount = 0;
    for (const s of t.screens) {
      if (state.seenScreens[s.id]) seenCount++;
    }
    const direct = Boolean(state.seenTheatresDirect[t.id]);
    const isSeen = seenCount > 0 || direct;
    const isCompleted = total > 0 && seenCount === total;
    const isPartial = total > 1 && seenCount > 0 && seenCount < total;
    return { total, seenCount, direct, isSeen, isCompleted, isPartial };
  }

  function getTheatreById(id) {
    return state.theatres.find((t) => t.id === id) || null;
  }

  function getLatestLogForTheatre(theatreId) {
    const matches = state.logs.filter((l) => l.theatreId === theatreId);
    if (!matches.length) return null;
    matches.sort((a, b) => (b.date || "").localeCompare(a.date || "") || (b.createdAt || 0) - (a.createdAt || 0));
    return matches[0];
  }

  function getLatestLogForScreen(screenId) {
    const matches = state.logs.filter((l) => l.screenId === screenId);
    if (!matches.length) return null;
    matches.sort((a, b) => (b.date || "").localeCompare(a.date || "") || (b.createdAt || 0) - (a.createdAt || 0));
    return matches[0];
  }

  function getAllGroups() {
    const set = new Set([...SINGLE_GROUPS, ...MULTIPLEX_GROUPS]);
    for (const t of state.theatres) set.add(t.group);
    return Array.from(set);
  }

  function getSpecialFormatHighlight(t) {
    const found = [];
    for (const s of t.screens) {
      if (s.format && SPECIAL_FORMAT_RE.test(s.format)) {
        if (!found.includes(s.format)) found.push(s.format);
      }
    }
    return found.slice(0, 3);
  }

  // =========================================================================
  // Toasts
  // =========================================================================
  function showToast(message, options = {}) {
    const region = document.getElementById("toastRegion");
    if (!region) return;
    const toast = document.createElement("div");
    toast.className = "toast" + (options.warn ? " warn" : "");

    const text = document.createElement("span");
    text.textContent = message;
    toast.appendChild(text);

    if (options.undo) {
      const btn = document.createElement("button");
      btn.type = "button";
      btn.className = "toast-undo";
      btn.textContent = "Undo";
      btn.addEventListener("click", () => {
        restoreUndoSnapshot();
        toast.remove();
      });
      toast.appendChild(btn);
    }

    region.appendChild(toast);
    setTimeout(() => {
      toast.style.opacity = "0";
      toast.style.transform = "translateY(6px)";
      toast.style.transition = "all 0.2s ease";
      setTimeout(() => toast.remove(), 220);
    }, options.undo ? 4200 : 2600);
  }

  // =========================================================================
  // Actions
  // =========================================================================
  function toggleTheatreSeen(theatreId) {
    const t = getTheatreById(theatreId);
    if (!t) return;
    const st = getTheatreStats(t);
    snapshotForUndo();

    if (t.screens.length === 1) {
      const s = t.screens[0];
      if (state.seenScreens[s.id]) {
        delete state.seenScreens[s.id];
        delete state.seenTheatresDirect[t.id];
        showToast(`Unmarked ${t.name}`, { undo: true });
      } else {
        state.seenScreens[s.id] = true;
        delete state.seenTheatresDirect[t.id];
        showToast(`Marked ${t.name} as seen!`, { undo: true });
      }
    } else {
      if (st.isSeen) {
        // Clear all ticks on this theatre
        delete state.seenTheatresDirect[t.id];
        for (const s of t.screens) delete state.seenScreens[s.id];
        showToast(`Unmarked ${t.name}`, { undo: true });
      } else {
        // Mark theatre as visited immediately without forcing a screen guess
        state.seenTheatresDirect[t.id] = true;
        ui.expandedTheatres.add(t.id);
        showToast(`Marked ${t.name} as seen — tick exact screens below if you'd like!`, { undo: true });
      }
    }

    persistState();
    renderAll();
  }

  function toggleScreenSeen(theatreId, screenId) {
    const t = getTheatreById(theatreId);
    if (!t) return;
    const s = t.screens.find((sc) => sc.id === screenId);
    if (!s) return;

    snapshotForUndo();
    if (state.seenScreens[screenId]) {
      delete state.seenScreens[screenId];
      showToast(`Unmarked ${s.name} at ${t.name}`, { undo: true });
    } else {
      state.seenScreens[screenId] = true;
      // Upgrade from direct theatre-only tick to screen-level tracking
      delete state.seenTheatresDirect[theatreId];
      showToast(`Ticked ${s.name} · ${t.name}`, { undo: true });
    }

    persistState();
    renderAll();
  }

  function setAllScreensSeen(theatreId, markSeen) {
    const t = getTheatreById(theatreId);
    if (!t) return;
    snapshotForUndo();
    delete state.seenTheatresDirect[t.id];
    for (const s of t.screens) {
      if (markSeen) state.seenScreens[s.id] = true;
      else delete state.seenScreens[s.id];
    }
    persistState();
    renderAll();
    showToast(
      markSeen ? `All ${t.screens.length} screens ticked at ${t.name}` : `Cleared screens at ${t.name}`,
      { undo: true }
    );
  }

  function toggleExpandTheatre(theatreId) {
    if (ui.expandedTheatres.has(theatreId)) ui.expandedTheatres.delete(theatreId);
    else ui.expandedTheatres.add(theatreId);
    renderDirectory();
  }

  function deleteLog(logId) {
    const idx = state.logs.findIndex((l) => l.id === logId);
    if (idx === -1) return;
    snapshotForUndo();
    const removed = state.logs.splice(idx, 1)[0];
    persistState();
    renderAll();
    showToast(`Removed "${removed.movie}" from diary`, { undo: true });
  }

  // =========================================================================
  // Rendering: Stats & Filters
  // =========================================================================
  function renderStats() {
    let totalTheatres = state.theatres.length;
    let seenTheatres = 0;
    let totalScreens = 0;
    let seenScreens = 0;
    let singleTotal = 0;
    let singleSeen = 0;
    let multiTotal = 0;
    let multiSeen = 0;
    let specialSeen = 0;

    for (const t of state.theatres) {
      const st = getTheatreStats(t);
      totalScreens += st.total;
      seenScreens += st.seenCount;
      if (st.isSeen) seenTheatres++;

      if (t.category === "single") {
        singleTotal++;
        if (st.isSeen) singleSeen++;
      } else {
        multiTotal++;
        if (st.isSeen) multiSeen++;
      }

      for (const s of t.screens) {
        if (state.seenScreens[s.id] && s.format && SPECIAL_FORMAT_RE.test(s.format)) {
          specialSeen++;
        }
      }
    }

    const tPct = totalTheatres ? Math.round((seenTheatres / totalTheatres) * 100) : 0;
    const sPct = totalScreens ? Math.round((seenScreens / totalScreens) * 100) : 0;

    document.getElementById("statTheatresSeen").textContent = seenTheatres;
    document.getElementById("statTheatresTotal").textContent = totalTheatres;
    document.getElementById("statTheatrePct").textContent = `${tPct}%`;
    document.getElementById("barTheatres").style.width = `${tPct}%`;

    document.getElementById("statScreensSeen").textContent = seenScreens;
    document.getElementById("statScreensTotal").textContent = totalScreens;
    document.getElementById("statScreenPct").textContent = `${sPct}%`;
    document.getElementById("barScreens").style.width = `${sPct}%`;

    document.getElementById("statSingleSeen").textContent = `${singleSeen} / ${singleTotal}`;
    document.getElementById("statMultiSeen").textContent = `${multiSeen} / ${multiTotal}`;
    document.getElementById("statMoviesLogged").textContent = state.logs.length;
    document.getElementById("statSpecialSeen").textContent = specialSeen;
    document.getElementById("navDiaryCount").textContent = state.logs.length;
  }

  function renderGroupControls() {
    const groups = getAllGroups();
    const select = document.getElementById("groupSelect");
    const current = ui.group;

    select.innerHTML = `<option value="all">All Zones &amp; Chains</option>` +
      groups.map((g) => `<option value="${esc(g)}">${esc(g)}</option>`).join("");
    select.value = groups.includes(current) ? current : "all";

    const chipsEl = document.getElementById("groupChips");
    const chipCounts = {};
    for (const t of state.theatres) {
      if (ui.category !== "all" && t.category !== ui.category) continue;
      if (!chipCounts[t.group]) chipCounts[t.group] = { total: 0, seen: 0 };
      chipCounts[t.group].total++;
      if (getTheatreStats(t).isSeen) chipCounts[t.group].seen++;
    }

    const visibleGroups = groups.filter((g) => chipCounts[g]);
    chipsEl.innerHTML =
      `<button type="button" class="chip ${ui.group === "all" ? "active" : ""}" data-group="all">All Areas</button>` +
      visibleGroups.map((g) => {
        const c = chipCounts[g];
        return `<button type="button" class="chip ${ui.group === g ? "active" : ""}" data-group="${esc(g)}">
          ${esc(g)} <span class="chip-count">${c.seen}/${c.total}</span>
        </button>`;
      }).join("");
  }

  function getFilteredTheatres() {
    const q = ui.search.trim().toLowerCase();

    const filtered = state.theatres.filter((t) => {
      if (ui.category !== "all" && t.category !== ui.category) return false;
      if (ui.group !== "all" && t.group !== ui.group) return false;

      const st = getTheatreStats(t);
      if (ui.status === "seen" && !st.isSeen) return false;
      if (ui.status === "unseen" && st.isSeen) return false;
      if (ui.status === "completed" && !st.isCompleted) return false;

      if (q) {
        const screenText = t.screens.map((s) => `${s.name} ${s.format || ""}`).join(" ");
        const logText = state.logs
          .filter((l) => l.theatreId === t.id)
          .map((l) => `${l.movie} ${l.note || ""}`)
          .join(" ");
        const haystack = `${t.name} ${t.area} ${t.group} ${t.note || ""} ${screenText} ${logText}`.toLowerCase();
        if (!haystack.includes(q)) return false;
      }

      return true;
    });

    if (ui.sort === "name") {
      filtered.sort((a, b) => a.name.localeCompare(b.name));
    } else if (ui.sort === "seen-first") {
      filtered.sort((a, b) => Number(getTheatreStats(b).isSeen) - Number(getTheatreStats(a).isSeen) || a.name.localeCompare(b.name));
    } else if (ui.sort === "unseen-first") {
      filtered.sort((a, b) => Number(getTheatreStats(a).isSeen) - Number(getTheatreStats(b).isSeen) || a.name.localeCompare(b.name));
    } else if (ui.sort === "most-screens") {
      filtered.sort((a, b) => b.screens.length - a.screens.length || a.name.localeCompare(b.name));
    }

    return filtered;
  }

  // =========================================================================
  // Rendering: Theatre Card & Directory
  // =========================================================================
  function renderTheatreCard(t) {
    const st = getTheatreStats(t);
    const isMulti = t.screens.length > 1;
    const isExpanded = isMulti && ui.expandedTheatres.has(t.id);
    const latestLog = getLatestLogForTheatre(t.id);
    const specialFormats = getSpecialFormatHighlight(t);

    let tickClass = "tick-btn";
    let tickGlyph = "";
    let tickTitle = st.isSeen ? "Unmark theatre as seen" : "Mark theatre as seen";
    if (st.isCompleted || (t.screens.length === 1 && st.isSeen) || (st.direct && st.seenCount === 0)) {
      tickClass += " checked";
      tickGlyph = "✓";
    } else if (st.isPartial) {
      tickClass += " partial";
      tickGlyph = "–";
    }

    let badgeHtml = "";
    if (st.isCompleted || (t.screens.length === 1 && st.isSeen)) {
      badgeHtml = `<span class="seen-badge">Seen</span>`;
    } else if (st.isPartial) {
      badgeHtml = `<span class="seen-badge partial">${st.seenCount}/${st.total} screens</span>`;
    } else if (st.direct) {
      badgeHtml = `<span class="seen-badge">Seen</span>`;
    }

    const screenCountLabel = t.screens.length === 1 ? "1 screen" : `${t.screens.length} screens`;
    const formatTagsHtml = specialFormats.map((f) => `<span class="tag format">${esc(f)}</span>`).join("");

    const singleFormatTag =
      t.screens.length === 1 && t.screens[0].format && t.screens[0].format !== "Single Screen" && !specialFormats.includes(t.screens[0].format)
        ? `<span class="tag format">${esc(t.screens[0].format)}</span>`
        : "";

    const latestMovieHtml = latestLog
      ? `<div class="latest-movie">🎬 Last logged: <strong>${esc(latestLog.movie)}</strong>${latestLog.date ? ` · ${esc(formatDate(latestLog.date))}` : ""}</div>`
      : "";

    let screensPanelHtml = "";
    if (isExpanded) {
      const screenItemsHtml = t.screens.map((s) => {
        const scSeen = Boolean(state.seenScreens[s.id]);
        const scLog = getLatestLogForScreen(s.id);
        const subText = scLog
          ? scLog.movie
          : (s.format || "");
        const subClass = scLog ? "screen-sub movie-sub" : "screen-sub";

        return `<div class="screen-item ${scSeen ? "is-seen" : ""}">
          <button type="button" class="screen-tick ${scSeen ? "checked" : ""}"
            data-action="toggle-screen" data-theatre-id="${esc(t.id)}" data-screen-id="${esc(s.id)}"
            title="${scSeen ? "Unmark" : "Mark"} ${esc(s.name)} as seen"
            aria-label="${scSeen ? "Unmark" : "Mark"} ${esc(s.name)} as seen">${scSeen ? "✓" : ""}</button>
          <div class="screen-label" data-action="toggle-screen" data-theatre-id="${esc(t.id)}" data-screen-id="${esc(s.id)}">
            <span class="screen-name" title="${esc(s.name)}">${esc(s.name)}</span>
            ${subText ? `<span class="${subClass}" title="${esc(subText)}">${esc(subText)}</span>` : ""}
          </div>
          <button type="button" class="screen-log-btn"
            data-action="open-log" data-theatre-id="${esc(t.id)}" data-screen-id="${esc(s.id)}"
            title="Log movie for ${esc(s.name)}" aria-label="Log movie for ${esc(s.name)}">✎</button>
        </div>`;
      }).join("");

      screensPanelHtml = `<div class="screens-panel">
        <div class="screens-toolbar">
          <span>${st.seenCount} of ${st.total} screens ticked</span>
          <div class="screens-toolbar-actions">
            ${st.seenCount < st.total
              ? `<button type="button" class="text-btn" data-action="mark-all-screens" data-theatre-id="${esc(t.id)}">Tick all</button>`
              : ""}
            ${st.seenCount > 0
              ? `<button type="button" class="text-btn" data-action="clear-all-screens" data-theatre-id="${esc(t.id)}">Clear</button>`
              : ""}
          </div>
        </div>
        <div class="screens-grid">${screenItemsHtml}</div>
      </div>`;
    }

    const logTargetScreenId = t.screens[0] ? t.screens[0].id : "";

    return `<article class="theatre-card ${st.isSeen ? "is-seen" : ""}" data-theatre-id="${esc(t.id)}">
      <div class="card-main">
        <button type="button" class="${tickClass}"
          data-action="toggle-theatre" data-theatre-id="${esc(t.id)}"
          title="${esc(tickTitle)}" aria-label="${esc(tickTitle)}">${tickGlyph}</button>

        <div class="card-info">
          <div class="card-title-row">
            <h4 class="theatre-name">${esc(t.name)}</h4>
            ${badgeHtml}
          </div>
          <p class="theatre-area">${esc(t.area)}</p>
          <div class="theatre-meta-line">
            <span class="tag screens">${screenCountLabel}</span>
            ${formatTagsHtml}
            ${singleFormatTag}
            ${t.note ? `<span class="tag">${esc(t.note)}</span>` : ""}
          </div>
          ${latestMovieHtml}
        </div>
      </div>

      <div class="card-footer-actions">
        <div class="card-action-group">
          ${isMulti
            ? `<button type="button" class="mini-btn accent" data-action="toggle-expand" data-theatre-id="${esc(t.id)}">
                ${isExpanded ? "▾ Hide screens" : `▸ Screens (${st.seenCount}/${st.total})`}
              </button>`
            : `<button type="button" class="mini-btn accent" data-action="open-log" data-theatre-id="${esc(t.id)}" data-screen-id="${esc(logTargetScreenId)}">
                🎬 Log movie
              </button>`}
          ${isMulti
            ? `<button type="button" class="mini-btn" data-action="open-log" data-theatre-id="${esc(t.id)}" data-screen-id="${esc(logTargetScreenId)}">
                🎬 Log
              </button>`
            : ""}
        </div>
        <button type="button" class="mini-btn" data-action="manage-screens" data-theatre-id="${esc(t.id)}" title="Add, rename, or update screen formats">
          ⚙ Screens
        </button>
      </div>

      ${screensPanelHtml}
    </article>`;
  }

  function renderDirectory() {
    const container = document.getElementById("directoryContent");
    const resultsCount = document.getElementById("resultsCount");
    const clearFiltersBtn = document.getElementById("clearFiltersBtn");
    const list = getFilteredTheatres();

    const hasFilters = Boolean(
      ui.search.trim() || ui.category !== "all" || ui.status !== "all" || ui.group !== "all"
    );
    clearFiltersBtn.hidden = !hasFilters;
    resultsCount.textContent = `Showing ${list.length} ${list.length === 1 ? "theatre" : "theatres"}`;

    if (!list.length) {
      container.innerHTML = `<div class="empty-state">
        <h3>No theatres match your filters</h3>
        <p>Try clearing your search or switching zone/status filters, or add a new theatre to your directory.</p>
        <button type="button" class="btn btn-primary btn-sm" id="emptyClearBtn">Reset filters</button>
      </div>`;
      const btn = document.getElementById("emptyClearBtn");
      if (btn) btn.addEventListener("click", resetFilters);
      return;
    }

    // In non-directory sort modes, show a clean flat grid
    if (ui.sort !== "directory") {
      container.innerHTML = `<div class="theatre-grid">${list.map(renderTheatreCard).join("")}</div>`;
      return;
    }

    const categories = [
      { key: "single", title: "1. Single-Screen Theatres & Classic Twin Halls" },
      { key: "multiplex", title: "2. Major Multiplex Properties" }
    ];

    let html = "";
    for (const cat of categories) {
      const items = list.filter((t) => t.category === cat.key);
      if (!items.length) continue;

      const seenInCat = items.filter((t) => getTheatreStats(t).isSeen).length;
      const screensInCat = items.reduce((sum, t) => sum + t.screens.length, 0);

      // Group preserving order
      const groupOrder = [];
      const groupMap = {};
      for (const item of items) {
        if (!groupMap[item.group]) {
          groupMap[item.group] = [];
          groupOrder.push(item.group);
        }
        groupMap[item.group].push(item);
      }

      let groupsHtml = "";
      for (const gName of groupOrder) {
        const gItems = groupMap[gName];
        const gSeen = gItems.filter((t) => getTheatreStats(t).isSeen).length;
        const gScreens = gItems.reduce((sum, t) => sum + t.screens.length, 0);
        groupsHtml += `<div class="group-block">
          <div class="group-heading">
            <h3>${esc(gName)}</h3>
            <span class="group-progress">${gSeen}/${gItems.length} seen · ${gScreens} ${gScreens === 1 ? "screen" : "screens"}</span>
          </div>
          <div class="theatre-grid">
            ${gItems.map(renderTheatreCard).join("")}
          </div>
        </div>`;
      }

      html += `<section class="major-section">
        <div class="major-section-header">
          <h2>${esc(cat.title)}</h2>
          <span class="section-meta">${seenInCat}/${items.length} theatres · ${screensInCat} screens</span>
        </div>
        ${groupsHtml}
      </section>`;
    }

    container.innerHTML = html;
  }

  // =========================================================================
  // Rendering: Watch Diary View
  // =========================================================================
  function renderDiary() {
    const el = document.getElementById("diaryList");
    const q = ui.diarySearch.trim().toLowerCase();

    const sorted = [...state.logs].sort(
      (a, b) => (b.date || "").localeCompare(a.date || "") || (b.createdAt || 0) - (a.createdAt || 0)
    );

    const filtered = sorted.filter((l) => {
      if (!q) return true;
      const t = getTheatreById(l.theatreId);
      const s = t ? t.screens.find((sc) => sc.id === l.screenId) : null;
      const text = `${l.movie} ${l.note || ""} ${t ? t.name + " " + t.area : ""} ${s ? s.name : ""}`.toLowerCase();
      return text.includes(q);
    });

    if (!filtered.length) {
      el.innerHTML = `<div class="empty-state">
        <h3>${state.logs.length ? "No matching diary entries" : "No movies logged yet"}</h3>
        <p>${state.logs.length ? "Try a different search keyword." : "Click “Log movie” on any theatre or screen in the directory to record what you watched."}</p>
        ${!state.logs.length ? `<button type="button" class="btn btn-primary btn-sm" id="diaryGoDirBtn">Browse Directory</button>` : ""}
      </div>`;
      const goBtn = document.getElementById("diaryGoDirBtn");
      if (goBtn) goBtn.addEventListener("click", () => switchView("directory"));
      return;
    }

    el.innerHTML = filtered.map((l) => {
      const t = getTheatreById(l.theatreId);
      const s = t ? t.screens.find((sc) => sc.id === l.screenId) : null;
      const stars = l.rating ? "★".repeat(Number(l.rating)) + "☆".repeat(5 - Number(l.rating)) : "";
      const venueLine = t
        ? `${t.name}${s ? ` · ${s.name}${s.format && s.format !== "Single Screen" ? ` (${s.format})` : ""}` : ""} — ${t.area}`
        : "Removed theatre";

      return `<div class="diary-card">
        <div>
          <h3 class="diary-movie">${esc(l.movie)}</h3>
          <div class="diary-meta">${esc(venueLine)}</div>
          ${l.note ? `<p class="diary-note">“${esc(l.note)}”</p>` : ""}
        </div>
        <div class="diary-right">
          ${l.date ? `<span class="diary-date">${esc(formatDate(l.date))}</span>` : ""}
          ${stars ? `<span class="diary-rating" aria-label="${l.rating} out of 5">${stars}</span>` : ""}
          <button type="button" class="mini-btn" data-delete-log="${esc(l.id)}">Remove</button>
        </div>
      </div>`;
    }).join("");
  }

  function renderAll() {
    renderStats();
    renderGroupControls();
    renderDirectory();
    renderDiary();
  }

  // =========================================================================
  // Modals
  // =========================================================================
  function openModal(id) {
    const el = document.getElementById(id);
    if (el) el.hidden = false;
  }

  function closeModal(id) {
    const el = document.getElementById(id);
    if (el) el.hidden = true;
  }

  function openLogModal(theatreId, screenId) {
    const t = getTheatreById(theatreId);
    if (!t) return;
    const s = t.screens.find((sc) => sc.id === screenId) || t.screens[0] || null;

    document.getElementById("logTheatreId").value = t.id;
    document.getElementById("logScreenId").value = s ? s.id : "";
    document.getElementById("logModalEyebrow").textContent = s ? `${s.name}${s.format ? ` · ${s.format}` : ""}` : "Log Movie Visit";
    document.getElementById("logModalTitle").textContent = t.name;
    document.getElementById("logMovieInput").value = "";
    document.getElementById("logDateInput").value = todayISO();
    document.getElementById("logRatingInput").value = "";
    document.getElementById("logNoteInput").value = "";

    const history = state.logs
      .filter((l) => l.theatreId === t.id && (!s || l.screenId === s.id))
      .sort((a, b) => (b.date || "").localeCompare(a.date || "") || (b.createdAt || 0) - (a.createdAt || 0));

    const histSection = document.getElementById("logHistorySection");
    const histList = document.getElementById("logHistoryList");
    if (history.length) {
      histSection.hidden = false;
      histList.innerHTML = history.map((l) => `<li class="history-item">
        <div>
          <strong>${esc(l.movie)}</strong>
          ${l.date ? `<span class="muted"> · ${esc(formatDate(l.date))}</span>` : ""}
          ${l.note ? `<div class="muted">${esc(l.note)}</div>` : ""}
        </div>
        <button type="button" class="mini-btn" data-delete-log="${esc(l.id)}">✕</button>
      </li>`).join("");
    } else {
      histSection.hidden = true;
      histList.innerHTML = "";
    }

    openModal("logModal");
    setTimeout(() => document.getElementById("logMovieInput").focus(), 40);
  }

  let managingTheatreId = null;

  function renderManageScreensList(t) {
    const list = document.getElementById("manageScreensList");
    list.innerHTML = t.screens.map((s) => `<li class="manage-screen-row" data-screen-id="${esc(s.id)}">
      <input type="text" class="ms-name" value="${esc(s.name)}" aria-label="Screen name" placeholder="Screen name" />
      <input type="text" class="ms-format" value="${esc(s.format || "")}" aria-label="Screen format" placeholder="Format (e.g., IMAX, 4DX)" />
      <button type="button" class="icon-btn" data-remove-screen="${esc(s.id)}" title="Remove screen" aria-label="Remove screen" ${t.screens.length <= 1 ? "disabled style='opacity:.4;cursor:not-allowed;'" : ""}>🗑</button>
    </li>`).join("");
  }

  function openScreensModal(theatreId) {
    const t = getTheatreById(theatreId);
    if (!t) return;
    managingTheatreId = theatreId;
    document.getElementById("screensModalTitle").textContent = t.name;
    document.getElementById("addScreenName").value = `Screen ${t.screens.length + 1}`;
    document.getElementById("addScreenFormat").value = "";
    renderManageScreensList(t);
    openModal("screensModal");
  }

  function syncNewTheatreGroupOptions() {
    const cat = document.getElementById("newTheatreCategory").value;
    const sel = document.getElementById("newTheatreGroup");
    const opts = cat === "single" ? SINGLE_GROUPS : MULTIPLEX_GROUPS;
    sel.innerHTML = opts.map((g) => `<option value="${esc(g)}">${esc(g)}</option>`).join("");
  }

  function switchView(viewName) {
    ui.view = viewName;
    document.getElementById("directoryView").hidden = viewName !== "directory";
    document.getElementById("diaryView").hidden = viewName !== "diary";
    document.querySelectorAll(".nav-link").forEach((btn) => {
      btn.classList.toggle("active", btn.dataset.view === viewName);
    });
    window.scrollTo({ top: 0, behavior: "smooth" });
  }

  function resetFilters() {
    ui.search = "";
    ui.category = "all";
    ui.status = "all";
    ui.group = "all";
    ui.sort = "directory";
    document.getElementById("searchInput").value = "";
    document.getElementById("clearSearchBtn").hidden = true;
    document.getElementById("sortSelect").value = "directory";
    document.querySelectorAll("[data-category]").forEach((b) => b.classList.toggle("active", b.dataset.category === "all"));
    document.querySelectorAll("[data-status]").forEach((b) => b.classList.toggle("active", b.dataset.status === "all"));
    renderGroupControls();
    renderDirectory();
  }

  // =========================================================================
  // Theme & Backup
  // =========================================================================
  function applyTheme(theme) {
    document.documentElement.setAttribute("data-theme", theme);
    document.getElementById("themeIcon").textContent = theme === "dark" ? "☀" : "☾";
    try { localStorage.setItem(THEME_KEY, theme); } catch (_) {}
  }

  function initTheme() {
    let theme = "dark";
    try {
      const saved = localStorage.getItem(THEME_KEY);
      if (saved === "light" || saved === "dark") theme = saved;
    } catch (_) {}
    applyTheme(theme);
  }

  function exportBackup() {
    const payload = JSON.stringify(state, null, 2);
    const blob = new Blob([payload], { type: "application/json" });
    const url = URL.createObjectURL(blob);
    const a = document.createElement("a");
    a.href = url;
    a.download = `bengaluru-cinemas-backup-${todayISO()}.json`;
    document.body.appendChild(a);
    a.click();
    a.remove();
    URL.revokeObjectURL(url);
    showToast("Exported backup JSON file.");
  }

  function importBackup(file) {
    if (!file) return;
    const reader = new FileReader();
    reader.onload = () => {
      try {
        const parsed = JSON.parse(String(reader.result));
        if (!parsed || !Array.isArray(parsed.theatres)) {
          showToast("Invalid backup file format.", { warn: true });
          return;
        }
        state = {
          version: 1,
          theatres: parsed.theatres,
          seenScreens: parsed.seenScreens || {},
          seenTheatresDirect: parsed.seenTheatresDirect || {},
          logs: Array.isArray(parsed.logs) ? parsed.logs : []
        };
        persistState();
        renderAll();
        showToast("Backup imported successfully!");
      } catch (err) {
        showToast("Could not read JSON backup file.", { warn: true });
      }
    };
    reader.readAsText(file);
  }

  // =========================================================================
  // Event Binding
  // =========================================================================
  function bindEvents() {
    // Navigation views
    document.querySelectorAll(".nav-link").forEach((btn) => {
      btn.addEventListener("click", () => switchView(btn.dataset.view));
    });

    document.getElementById("brandLink").addEventListener("click", (e) => {
      e.preventDefault();
      switchView("directory");
    });

    // Theme toggle
    document.getElementById("themeToggle").addEventListener("click", () => {
      const current = document.documentElement.getAttribute("data-theme") || "dark";
      applyTheme(current === "dark" ? "light" : "dark");
    });

    // Backup dropdown
    const backupMenu = document.getElementById("backupMenu");
    const backupBtn = document.getElementById("backupMenuBtn");
    backupBtn.addEventListener("click", (e) => {
      e.stopPropagation();
      backupMenu.hidden = !backupMenu.hidden;
    });
    document.addEventListener("click", (e) => {
      if (!backupMenu.hidden && !backupMenu.contains(e.target) && e.target !== backupBtn) {
        backupMenu.hidden = true;
      }
    });

    document.getElementById("exportBtn").addEventListener("click", () => {
      backupMenu.hidden = true;
      exportBackup();
    });

    document.getElementById("importFileInput").addEventListener("change", (e) => {
      backupMenu.hidden = true;
      importBackup(e.target.files[0]);
      e.target.value = "";
    });

    document.getElementById("expandAllBtn").addEventListener("click", () => {
      backupMenu.hidden = true;
      state.theatres.forEach((t) => {
        if (t.screens.length > 1) ui.expandedTheatres.add(t.id);
      });
      renderDirectory();
    });

    document.getElementById("collapseAllBtn").addEventListener("click", () => {
      backupMenu.hidden = true;
      ui.expandedTheatres.clear();
      renderDirectory();
    });

    document.getElementById("resetProgressBtn").addEventListener("click", () => {
      backupMenu.hidden = true;
      if (!confirm("Reset all seen ticks and movie logs? Your custom theatres and screens will stay.")) return;
      state.seenScreens = {};
      state.seenTheatresDirect = {};
      state.logs = [];
      persistState();
      renderAll();
      showToast("Progress reset.");
    });

    document.getElementById("resetAllBtn").addEventListener("click", () => {
      backupMenu.hidden = true;
      if (!confirm("Restore the default Bengaluru theatre directory and erase all saved progress?")) return;
      state = createEmptyState();
      ui.expandedTheatres.clear();
      persistState();
      renderAll();
      showToast("Restored default directory.");
    });

    // Search
    const searchInput = document.getElementById("searchInput");
    const clearSearchBtn = document.getElementById("clearSearchBtn");
    searchInput.addEventListener("input", () => {
      ui.search = searchInput.value;
      clearSearchBtn.hidden = !ui.search;
      renderDirectory();
    });
    clearSearchBtn.addEventListener("click", () => {
      ui.search = "";
      searchInput.value = "";
      clearSearchBtn.hidden = true;
      renderDirectory();
      searchInput.focus();
    });

    // Category segmented buttons
    document.querySelectorAll("[data-category]").forEach((btn) => {
      btn.addEventListener("click", () => {
        ui.category = btn.dataset.category;
        document.querySelectorAll("[data-category]").forEach((b) => b.classList.toggle("active", b === btn));
        // If current group does not exist in selected category, reset group
        if (ui.group !== "all") {
          const valid = state.theatres.some((t) => (ui.category === "all" || t.category === ui.category) && t.group === ui.group);
          if (!valid) ui.group = "all";
        }
        renderGroupControls();
        renderDirectory();
      });
    });

    // Status segmented buttons
    document.querySelectorAll("[data-status]").forEach((btn) => {
      btn.addEventListener("click", () => {
        ui.status = btn.dataset.status;
        document.querySelectorAll("[data-status]").forEach((b) => b.classList.toggle("active", b === btn));
        renderDirectory();
      });
    });

    // Group dropdown & sort
    document.getElementById("groupSelect").addEventListener("change", (e) => {
      ui.group = e.target.value;
      renderGroupControls();
      renderDirectory();
    });

    document.getElementById("sortSelect").addEventListener("change", (e) => {
      ui.sort = e.target.value;
      renderDirectory();
    });

    document.getElementById("clearFiltersBtn").addEventListener("click", resetFilters);

    // Group chips delegation
    document.getElementById("groupChips").addEventListener("click", (e) => {
      const chip = e.target.closest("[data-group]");
      if (!chip) return;
      ui.group = chip.dataset.group;
      renderGroupControls();
      renderDirectory();
    });

    // Directory card actions delegation
    document.getElementById("directoryContent").addEventListener("click", (e) => {
      const target = e.target.closest("[data-action]");
      if (!target) return;
      const action = target.dataset.action;
      const theatreId = target.dataset.theatreId;
      const screenId = target.dataset.screenId;

      if (action === "toggle-theatre") toggleTheatreSeen(theatreId);
      else if (action === "toggle-screen") toggleScreenSeen(theatreId, screenId);
      else if (action === "toggle-expand") toggleExpandTheatre(theatreId);
      else if (action === "mark-all-screens") setAllScreensSeen(theatreId, true);
      else if (action === "clear-all-screens") setAllScreensSeen(theatreId, false);
      else if (action === "open-log") openLogModal(theatreId, screenId);
      else if (action === "manage-screens") openScreensModal(theatreId);
    });

    // Diary search & delete
    document.getElementById("diarySearchInput").addEventListener("input", (e) => {
      ui.diarySearch = e.target.value;
      renderDiary();
    });

    document.getElementById("diaryList").addEventListener("click", (e) => {
      const del = e.target.closest("[data-delete-log]");
      if (del) deleteLog(del.dataset.deleteLog);
    });

    // Modal close buttons & backdrop click
    document.querySelectorAll("[data-close-modal]").forEach((btn) => {
      btn.addEventListener("click", () => closeModal(btn.dataset.closeModal));
    });
    document.querySelectorAll(".modal-backdrop").forEach((backdrop) => {
      backdrop.addEventListener("click", (e) => {
        if (e.target === backdrop) backdrop.hidden = true;
      });
    });
    document.addEventListener("keydown", (e) => {
      if (e.key === "Escape") {
        document.querySelectorAll(".modal-backdrop").forEach((m) => { m.hidden = true; });
        backupMenu.hidden = true;
      }
    });

    // Movie log form
    document.getElementById("logMovieForm").addEventListener("submit", (e) => {
      e.preventDefault();
      const theatreId = document.getElementById("logTheatreId").value;
      const screenId = document.getElementById("logScreenId").value;
      const movie = document.getElementById("logMovieInput").value.trim();
      const date = document.getElementById("logDateInput").value;
      const rating = document.getElementById("logRatingInput").value;
      const note = document.getElementById("logNoteInput").value.trim();
      if (!movie) return;

      snapshotForUndo();
      state.logs.push({
        id: `log-${Date.now()}-${Math.random().toString(36).slice(2, 6)}`,
        theatreId,
        screenId,
        movie,
        date,
        rating,
        note,
        createdAt: Date.now()
      });
      if (screenId) {
        state.seenScreens[screenId] = true;
        delete state.seenTheatresDirect[theatreId];
      } else {
        state.seenTheatresDirect[theatreId] = true;
      }

      persistState();
      renderAll();
      closeModal("logModal");
      showToast(`Logged "${movie}" & marked screen seen!`, { undo: true });
    });

    document.getElementById("logHistoryList").addEventListener("click", (e) => {
      const del = e.target.closest("[data-delete-log]");
      if (!del) return;
      deleteLog(del.dataset.deleteLog);
      const tId = document.getElementById("logTheatreId").value;
      const sId = document.getElementById("logScreenId").value;
      openLogModal(tId, sId);
    });

    // Add theatre modal
    document.getElementById("addTheatreBtn").addEventListener("click", () => {
      document.getElementById("theatreForm").reset();
      document.getElementById("newTheatreScreenCount").value = "1";
      syncNewTheatreGroupOptions();
      openModal("theatreModal");
      setTimeout(() => document.getElementById("newTheatreName").focus(), 40);
    });

    document.getElementById("newTheatreCategory").addEventListener("change", syncNewTheatreGroupOptions);

    document.getElementById("theatreForm").addEventListener("submit", (e) => {
      e.preventDefault();
      const name = document.getElementById("newTheatreName").value.trim();
      const area = document.getElementById("newTheatreArea").value.trim();
      const category = document.getElementById("newTheatreCategory").value;
      const group = document.getElementById("newTheatreGroup").value;
      const count = Math.max(1, Math.min(30, parseInt(document.getElementById("newTheatreScreenCount").value, 10) || 1));
      const note = document.getElementById("newTheatreNote").value.trim();
      if (!name || !area) return;

      const id = `${slugify(name)}-${Date.now().toString(36).slice(-4)}`;
      const screens = [];
      for (let i = 1; i <= count; i++) {
        screens.push({
          id: `${id}-s${i}`,
          name: count === 1 ? "Main Screen" : `Screen ${i}`,
          format: count === 1 ? "Single Screen" : ""
        });
      }

      state.theatres.push({ id, name, area, category, group, note, screens });
      if (count > 1) ui.expandedTheatres.add(id);
      persistState();
      renderAll();
      closeModal("theatreModal");
      showToast(`Added ${name} (${count} ${count === 1 ? "screen" : "screens"})`);
    });

    // Manage screens modal events
    const msList = document.getElementById("manageScreensList");
    msList.addEventListener("input", (e) => {
      const row = e.target.closest("[data-screen-id]");
      if (!row || !managingTheatreId) return;
      const t = getTheatreById(managingTheatreId);
      if (!t) return;
      const s = t.screens.find((sc) => sc.id === row.dataset.screenId);
      if (!s) return;
      if (e.target.classList.contains("ms-name")) s.name = e.target.value;
      if (e.target.classList.contains("ms-format")) s.format = e.target.value.trim();
      persistState();
      renderStats();
      renderDirectory();
    });

    msList.addEventListener("click", (e) => {
      const rem = e.target.closest("[data-remove-screen]");
      if (!rem || !managingTheatreId) return;
      const t = getTheatreById(managingTheatreId);
      if (!t || t.screens.length <= 1) return;
      const sId = rem.dataset.removeScreen;
      t.screens = t.screens.filter((sc) => sc.id !== sId);
      delete state.seenScreens[sId];
      persistState();
      renderManageScreensList(t);
      renderAll();
    });

    document.getElementById("addScreenForm").addEventListener("submit", (e) => {
      e.preventDefault();
      if (!managingTheatreId) return;
      const t = getTheatreById(managingTheatreId);
      if (!t) return;
      const name = document.getElementById("addScreenName").value.trim();
      const format = document.getElementById("addScreenFormat").value.trim();
      if (!name) return;

      t.screens.push({
        id: `${t.id}-s-${Date.now().toString(36)}`,
        name,
        format
      });
      ui.expandedTheatres.add(t.id);
      document.getElementById("addScreenName").value = `Screen ${t.screens.length + 1}`;
      document.getElementById("addScreenFormat").value = "";
      persistState();
      renderManageScreensList(t);
      renderAll();
      showToast(`Added ${name} to ${t.name}`);
    });
  }

  // =========================================================================
  // Boot
  // =========================================================================
  initTheme();
  bindEvents();
  renderAll();
})();
