(() => {
  const hostId = "lexilens-extension-host";
  const bubbleId = "lexilens-web-lookup-bubble";
  const lexilensExtensionVersion = "0.1.21";
  let cachedTriggerMode = "automatic";
  let cachedContextExplanationEnabled = true;
  let cachedHotkey = "e";
  let cachedAutoPronounceOnLookup = false;
  let lastConfigReadAt = 0;
  let pendingSelection = null;
  let extensionHost = null;
  let shadowRoot = null;

  function normalizeText(text) {
    return text.replace(/\s+/g, " ").trim();
  }

  function escapeHtml(str) {
    if (!str) return "";
    return String(str)
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;")
      .replace(/'/g, "&#039;");
  }

  function surroundingSentence(selectionText) {
    const sel = window.getSelection();
    if (!sel || sel.rangeCount === 0) return selectionText;
    const container = sel.getRangeAt(0).startContainer;
    const block = container.nodeType === Node.TEXT_NODE ? container.parentElement : container;
    const text = (block && block.textContent ? block.textContent : selectionText).replace(/\s+/g, " ").trim();
    const sentences = text.split(/(?<=[.!?。！？])\s+/);
    const hit = sentences.find((s) => s.includes(selectionText));
    return (hit || text).slice(0, 600);
  }

  function pingLexiLens() {
    fetch(`http://127.0.0.1:17625/extension-ping?version=${encodeURIComponent(lexilensExtensionVersion)}`, {
      method: "GET",
      cache: "no-store"
    }).catch(() => {});
  }

  function selectedText() {
    const selection = window.getSelection();
    if (!selection || selection.rangeCount === 0 || selection.isCollapsed) {
      return "";
    }
    return normalizeText(selection.toString());
  }

  function wordAtPoint(x, y) {
    const range = document.caretRangeFromPoint
      ? document.caretRangeFromPoint(x, y)
      : null;

    if (!range || !range.startContainer || range.startContainer.nodeType !== Node.TEXT_NODE) {
      return "";
    }

    const text = range.startContainer.textContent || "";
    let start = range.startOffset;
    let end = range.startOffset;
    while (start > 0 && /[\p{L}\p{N}'-]/u.test(text[start - 1])) {
      start -= 1;
    }
    while (end < text.length && /[\p{L}\p{N}'-]/u.test(text[end])) {
      end += 1;
    }

    return normalizeText(text.slice(start, end));
  }

  function selectionAnchorRect() {
    const selection = window.getSelection();
    if (!selection || selection.rangeCount === 0) {
      return null;
    }

    const rect = selection.getRangeAt(0).getBoundingClientRect();
    if (rect.width === 0 && rect.height === 0) {
      return null;
    }
    return rect;
  }

  function ensureShadowRoot() {
    extensionHost = document.getElementById(hostId);
    if (!extensionHost) {
      extensionHost = document.createElement("div");
      extensionHost.id = hostId;
      extensionHost.style.all = "initial";
      extensionHost.style.position = "absolute";
      extensionHost.style.top = "0";
      extensionHost.style.left = "0";
      extensionHost.style.zIndex = "2147483647";
      (document.body || document.documentElement).appendChild(extensionHost);
      shadowRoot = extensionHost.attachShadow({ mode: "open" });
    } else {
      shadowRoot = extensionHost.shadowRoot || extensionHost.attachShadow({ mode: "open" });
    }

    if (!shadowRoot.querySelector("link[data-lexilens-style]")) {
      try {
        if (typeof chrome !== "undefined" && chrome?.runtime && typeof chrome.runtime.getURL === "function") {
          const link = document.createElement("link");
          link.rel = "stylesheet";
          link.setAttribute("data-lexilens-style", "true");
          link.href = chrome.runtime.getURL("content.css");
          shadowRoot.appendChild(link);
        }
      } catch {}
    }
    return shadowRoot;
  }

  function getBubble() {
    return shadowRoot ? shadowRoot.getElementById(bubbleId) : document.getElementById(bubbleId);
  }

  function removeBubble() {
    const bubble = getBubble();
    if (bubble) {
      bubble.remove();
    }
    if (extensionHost) {
      extensionHost.remove();
      extensionHost = null;
      shadowRoot = null;
    }
  }

  async function webSelectionTriggerMode() {
    const now = Date.now();
    if (now - lastConfigReadAt < 1500) {
      return cachedTriggerMode;
    }

    try {
      const response = await fetch("http://127.0.0.1:17625/config", {
        method: "GET",
        cache: "no-store"
      });
      const config = await response.json();
      cachedTriggerMode = config.webSelectionTriggerMode === "controlKey" ? "controlKey" : "automatic";
      cachedContextExplanationEnabled = config.contextExplanationEnabled !== false;
      cachedHotkey = (typeof config.contextExplanationHotkey === "string" && config.contextExplanationHotkey.trim())
        ? config.contextExplanationHotkey.trim().toLowerCase()
        : "e";
      cachedAutoPronounceOnLookup = Boolean(config.autoPronounceOnLookup);
      lastConfigReadAt = now;
    } catch {
      cachedTriggerMode = "automatic";
      cachedContextExplanationEnabled = true;
      cachedHotkey = "e";
      cachedAutoPronounceOnLookup = false;
      lastConfigReadAt = now;
    }

    return cachedTriggerMode;
  }

  async function shouldShowForSelection(event) {
    const mode = await webSelectionTriggerMode();
    return mode === "automatic" || event.ctrlKey;
  }

  function rememberPendingSelection(text, rect) {
    pendingSelection = {
      text,
      rect: {
        top: rect.top,
        right: rect.right,
        bottom: rect.bottom,
        left: rect.left,
        width: rect.width,
        height: rect.height
      }
    };
  }

  function positionBubble(bubble, rect) {
    const margin = 12;
    const gap = 14;
    const viewportWidth = document.documentElement.clientWidth;
    const viewportHeight = window.innerHeight;
    const bubbleRect = bubble.getBoundingClientRect();
    const bubbleWidth = bubbleRect.width || 320;
    const bubbleHeight = bubbleRect.height || 220;

    const fitsBelow = rect.bottom + gap + bubbleHeight <= viewportHeight - margin;
    const fitsAbove = rect.top - gap - bubbleHeight >= margin;

    let top;
    if (fitsBelow || !fitsAbove) {
      top = window.scrollY + rect.bottom + gap;
      bubble.dataset.placement = "bottom";
    } else {
      top = window.scrollY + rect.top - gap - bubbleHeight;
      bubble.dataset.placement = "top";
    }

    let left = window.scrollX + rect.left + (rect.width / 2) - (bubbleWidth / 2);
    const minLeft = window.scrollX + margin;
    const maxLeft = window.scrollX + viewportWidth - bubbleWidth - margin;
    left = Math.min(Math.max(left, minLeft), Math.max(minLeft, maxLeft));

    bubble.style.top = `${Math.max(window.scrollY + margin, top)}px`;
    bubble.style.left = `${left}px`;
  }

  async function openInLexiLens(text) {
    const query = normalizeText(text);
    if (!query) {
      return;
    }
    try {
      const response = await fetch(`http://127.0.0.1:17625/open?text=${encodeURIComponent(query)}`, {
        method: "GET",
        cache: "no-store"
      });
      if (response.ok) {
        return;
      }
    } catch {
      // Fall back to custom scheme below.
    }

    const url = `lexilens://lookup?source=chrome-extension&text=${encodeURIComponent(query)}&nonce=${Date.now()}`;

    const frame = document.createElement("iframe");
    frame.style.display = "none";
    frame.src = url;
    document.documentElement.appendChild(frame);
    window.setTimeout(() => frame.remove(), 1500);

  }

  function setBubbleQuery(bubble, query) {
    bubble.dataset.query = query;
    bubble.querySelector(".lexilens-bubble-word").textContent = query;
    updateBubbleSavedState(bubble, false);
    bubble.querySelector(".lexilens-action-status").textContent = "";
  }

  function updateBubbleSavedState(bubble, saved) {
    const nextSaved = Boolean(saved);
    const saveButton = bubble.querySelector(".lexilens-save");
    bubble.dataset.saved = nextSaved ? "true" : "false";
    saveButton.textContent = nextSaved ? "已儲存" : "儲存";
    saveButton.classList.toggle("is-saved", nextSaved);
    saveButton.disabled = false;
  }

  async function saveInLexiLens(bubble) {
    const text = bubble.dataset.query || "";
    const saveButton = bubble.querySelector(".lexilens-save");
    const status = bubble.querySelector(".lexilens-action-status");
    if (!text) {
      return;
    }

    const isSaved = bubble.dataset.saved === "true";
    saveButton.disabled = true;
    status.textContent = isSaved ? "取消儲存中..." : "儲存中...";

    try {
      const endpoint = isSaved ? "unsave" : "save";
      const response = await fetch(`http://127.0.0.1:17625/${endpoint}?text=${encodeURIComponent(text)}`, {
        method: "GET",
        cache: "no-store"
      });
      const result = await response.json();
      if (!response.ok) {
        saveButton.disabled = false;
        status.textContent = isSaved ? "取消儲存失敗" : "儲存失敗";
        return;
      }

      updateBubbleSavedState(bubble, result.saved);
      status.textContent = "";
    } catch {
      saveButton.disabled = false;
      status.textContent = "請先開啟 LexiLens";
    }
  }

  async function speakInLexiLens(bubble) {
    const text = bubble.dataset.query || "";
    const status = bubble.querySelector(".lexilens-action-status");
    if (!text) {
      return;
    }

    try {
      const response = await fetch(`http://127.0.0.1:17625/speak?text=${encodeURIComponent(text)}`, {
        method: "GET",
        cache: "no-store"
      });
      status.textContent = response.ok ? "" : "播放失敗";
    } catch {
      status.textContent = "請先開啟 LexiLens";
    }
  }

  async function fetchSuggestions(text) {
    try {
      const response = await fetch(`http://127.0.0.1:17625/suggestions?text=${encodeURIComponent(text)}`, {
        method: "GET",
        cache: "no-store"
      });
      if (!response.ok) {
        return [];
      }
      const result = await response.json();
      return Array.isArray(result.suggestions) ? result.suggestions.slice(0, 5) : [];
    } catch {
      return [];
    }
  }

  function syncWithLexiLens(text) {
    const query = normalizeText(text);
    if (!query) {
      return;
    }

    fetch(`http://127.0.0.1:17625/sync?text=${encodeURIComponent(query)}`, {
      method: "GET",
      cache: "no-store"
    }).catch(() => {});
  }

  function renderSuggestions(body, suggestions, bubble) {
    if (!suggestions.length) {
      body.insertAdjacentHTML("beforeend", `<div class="lexilens-muted">沒有找到相近候選字。</div>`);
      return;
    }

    const list = document.createElement("div");
    list.className = "lexilens-suggestions";
    const label = document.createElement("div");
    label.className = "lexilens-suggestions-label";
    label.textContent = "你是不是要查";
    list.appendChild(label);

    suggestions.forEach((suggestion) => {
      const item = document.createElement("button");
      item.type = "button";
      item.className = "lexilens-suggestion";
      item.innerHTML = `
        <span class="lexilens-suggestion-query"></span>
        <span class="lexilens-suggestion-translation"></span>
      `;
      item.querySelector(".lexilens-suggestion-query").textContent = suggestion.query || "";
      item.querySelector(".lexilens-suggestion-translation").textContent = suggestion.translation || suggestion.sourceLabel || "";
      item.addEventListener("pointerdown", (event) => {
        event.preventDefault();
        event.stopPropagation();
        const nextQuery = normalizeText(suggestion.query || "");
        if (!nextQuery) {
          return;
        }
        setBubbleQuery(bubble, nextQuery);
        lookupInline(nextQuery, bubble);
      });
      list.appendChild(item);
    });

    body.appendChild(list);
  }

  async function lookupInline(text, bubble) {
    const body = bubble.querySelector(".lexilens-bubble-body");
    const detailButton = bubble.querySelector(".lexilens-primary");
    const saveButton = bubble.querySelector(".lexilens-save");
    detailButton.disabled = true;
    saveButton.disabled = true;
    body.innerHTML = `<div class="lexilens-loading">查詢中...</div>`;
    syncWithLexiLens(text);

    try {
      const response = await fetch(`http://127.0.0.1:17625/lookup?text=${encodeURIComponent(text)}`, {
        method: "GET",
        cache: "no-store"
      });
      const result = await response.json();

      if (!response.ok || !result.found) {
        const words = text.trim().split(/\s+/);
        if (words.length >= 2) {
          bubble.classList.add("is-passage");
          bubble.innerHTML = `
            <div class="lexilens-bubble-title">LexiLens</div>
            <div class="lexilens-bubble-body">
              <div class="lexilens-loading">翻譯中...</div>
            </div>
            <div class="lexilens-bubble-actions">
              <button type="button" class="lexilens-ai-polish-btn">✨ AI 精修</button>
              <button type="button" class="lexilens-copy-btn">複製譯文</button>
              <button type="button" class="lexilens-speak" aria-label="播放發音" title="播放發音">
                <svg viewBox="0 0 24 24" aria-hidden="true">
                  <path d="M11 5 6.5 9H3v6h3.5L11 19V5Z"></path>
                  <path d="M15.5 8.5a5 5 0 0 1 0 7"></path>
                  <path d="M18.5 5.5a9 9 0 0 1 0 13"></path>
                </svg>
              </button>
              <button type="button" class="lexilens-secondary">關閉</button>
            </div>
            <div class="lexilens-action-status" aria-live="polite"></div>
          `;
          bubble.dataset.query = text;
          const copyBtn = bubble.querySelector(".lexilens-copy-btn");
          copyBtn.addEventListener("pointerdown", async (event) => {
            event.preventDefault();
            event.stopPropagation();
            const translation = bubble.dataset.translation || "";
            if (translation) {
              await navigator.clipboard.writeText(translation);
              copyBtn.textContent = "已複製！";
              setTimeout(() => { copyBtn.textContent = "複製譯文"; }, 1500);
            }
          });
          const polishBtn = bubble.querySelector(".lexilens-ai-polish-btn");
          polishBtn.addEventListener("pointerdown", async (event) => {
            event.preventDefault();
            event.stopPropagation();
            if (polishBtn.disabled) return;
            polishBtn.disabled = true;
            polishBtn.textContent = "✨ 精修中...";
            try {
              const response = await fetch(`http://127.0.0.1:17625/translate?text=${encodeURIComponent(text)}`, {
                method: "GET",
                cache: "no-store"
              });
              const result = await response.json();
              if (response.ok && result.status === "translated" && result.translation) {
                const badge = bubble.querySelector(".lexilens-passage-badge");
                if (badge) badge.textContent = `✨ AI 精修 (${result.provider || "本機 AI"})`;
                const transEl = bubble.querySelector(".lexilens-passage-translation");
                if (transEl) transEl.textContent = result.translation;
                bubble.dataset.translation = result.translation;
                polishBtn.textContent = "✅ 已精修";
              } else {
                polishBtn.textContent = "精修失敗";
                setTimeout(() => { polishBtn.textContent = "✨ AI 精修"; polishBtn.disabled = false; }, 2000);
              }
            } catch {
              polishBtn.textContent = "連線失敗";
              setTimeout(() => { polishBtn.textContent = "✨ AI 精修"; polishBtn.disabled = false; }, 2000);
            }
          });
          bubble.querySelector(".lexilens-secondary").addEventListener("pointerdown", (event) => {
            event.preventDefault();
            event.stopPropagation();
            removeBubble();
          });
          bubble.querySelector(".lexilens-speak").addEventListener("pointerdown", (event) => {
            event.preventDefault();
            event.stopPropagation();
            speakInLexiLens(bubble);
          });
          translateInline(text, bubble);
          return;
        }

        body.innerHTML = `
          <div class="lexilens-empty">找不到本機字典結果</div>
          <div class="lexilens-muted">可點候選字重新查詢，或開啟 LexiLens 查看詳細資訊。</div>
        `;
        renderSuggestions(body, await fetchSuggestions(text), bubble);
        detailButton.disabled = false;
        saveButton.disabled = false;
        return;
      }

      body.innerHTML = `
        <div class="lexilens-match-note"></div>
        <div class="lexilens-translation"></div>
        <div class="lexilens-meta"></div>
        <div class="lexilens-definition"></div>
        <div class="lexilens-source"></div>
      `;
      const requestedQuery = normalizeText(result.requestedQuery || text);
      const matchedQuery = normalizeText(result.matchedQuery || result.query || "");
      const matchType = result.matchType || "exact";
      const note = bubble.querySelector(".lexilens-match-note");
      if (matchType !== "exact" && requestedQuery && matchedQuery && requestedQuery.toLowerCase() !== matchedQuery.toLowerCase()) {
        note.textContent = `已改查 base form：${matchedQuery}（原查詢：${requestedQuery}）`;
        note.hidden = false;
        bubble.dataset.query = matchedQuery;
      } else {
        note.hidden = true;
        bubble.dataset.query = result.query || text;
      }
      bubble.querySelector(".lexilens-translation").textContent = result.translation || result.definition || result.query;
      bubble.querySelector(".lexilens-meta").textContent = [result.partOfSpeech, result.phonetic].filter(Boolean).join(" · ");
      bubble.querySelector(".lexilens-definition").textContent = result.definition || "";
      bubble.querySelector(".lexilens-source").textContent = result.sourceLabel || "LexiLens";
      updateBubbleSavedState(bubble, result.saved);
      detailButton.disabled = false;

      if (cachedAutoPronounceOnLookup) {
        speakInLexiLens(bubble);
      }

      if (!cachedContextExplanationEnabled) {
        return;
      }

      const sentence = surroundingSentence(text);
      const word = matchedQuery || text;
      const hotkey = cachedHotkey || "e";

      const contextEl = document.createElement("div");
      contextEl.className = "lexilens-context";
      contextEl.innerHTML = `
        <div class="lexilens-context-title">語境解讀</div>
        <button type="button" class="lexilens-context-trigger">語境解讀 (${hotkey.toUpperCase()})</button>
        <div class="lexilens-context-body"></div>
      `;
      body.appendChild(contextEl);
      const triggerButton = contextEl.querySelector(".lexilens-context-trigger");
      const contextBody = contextEl.querySelector(".lexilens-context-body");

      let triggered = false;
      function runExplain() {
        if (triggered) {
          return;
        }
        triggered = true;
        triggerButton.remove();
        document.removeEventListener("keydown", onHotkey, true);
        contextBody.innerHTML = `<div class="lexilens-loading">解讀中…</div>`;
        fetch(`http://127.0.0.1:17625/explain?word=${encodeURIComponent(word)}&sentence=${encodeURIComponent(sentence)}`, {
          method: "GET",
          cache: "no-store"
        })
          .then((r) => r.json())
          .then((data) => {
            if (data.status === "explained" && data.explanation) {
              contextBody.textContent = data.explanation;
            } else if (data.status === "timedOut") {
              contextBody.innerHTML = `<span class="lexilens-muted">語境解讀逾時。</span>`;
            } else if (data.status === "unavailable") {
              contextBody.innerHTML = `<span class="lexilens-muted">未設定 AI CLI,請在 LexiLens 設定中選擇。</span>`;
            } else {
              contextBody.innerHTML = `<span class="lexilens-muted">語境解讀失敗。</span>`;
            }
          })
          .catch(() => {
            contextBody.innerHTML = `<span class="lexilens-muted">無法連線到 LexiLens。</span>`;
          });
      }
      function onHotkey(event) {
        if (!document.documentElement.contains(contextEl)) {
          document.removeEventListener("keydown", onHotkey, true);
          return;
        }
        const active = document.activeElement;
        if (active && (active.tagName === "INPUT" || active.tagName === "TEXTAREA" || active.isContentEditable)) {
          return;
        }
        if (event.key && event.key.toLowerCase() === (cachedHotkey || "e")) {
          event.preventDefault();
          runExplain();
        }
      }
      triggerButton.addEventListener("click", runExplain);
      document.addEventListener("keydown", onHotkey, true);
    } catch {
      body.innerHTML = `
        <div class="lexilens-empty">LexiLens App 尚未連線</div>
        <div class="lexilens-muted">請先開啟 LexiLens，再重新選字查詢。</div>
      `;
      detailButton.disabled = false;
      saveButton.disabled = false;
    }
  }

  function isPassageSelection(text) {
    const trimmed = text.trim();
    const words = trimmed.split(/\s+/);
    if (/[.!?。！？\n\r]/.test(trimmed) && trimmed.length > 12) return true;
    if (words.length > 5) return true;
    if (trimmed.length > 45) return true;
    return false;
  }

  function renderPassage(body, { badge, source, translation, loading, error }) {
    body.innerHTML = `
      <div class="lexilens-passage-badge"></div>
      <div class="lexilens-passage-source"></div>
      <div class="lexilens-passage-translation" style="display:none"></div>
      <div class="lexilens-loading" style="display:none"></div>
      <div class="lexilens-muted" style="display:none"></div>
    `;
    const badgeEl = body.querySelector(".lexilens-passage-badge");
    const sourceEl = body.querySelector(".lexilens-passage-source");
    const transEl = body.querySelector(".lexilens-passage-translation");
    const loadEl = body.querySelector(".lexilens-loading");
    const muteEl = body.querySelector(".lexilens-muted");

    badgeEl.textContent = badge || "⚡ 即時快譯";
    sourceEl.textContent = source || "";

    if (translation) {
      transEl.textContent = translation;
      transEl.style.display = "";
    }
    if (loading) {
      loadEl.textContent = loading;
      loadEl.style.display = "";
    }
    if (error) {
      muteEl.textContent = error;
      muteEl.style.display = "";
    }
  }

  async function translateInline(text, bubble) {
    const body = bubble.querySelector(".lexilens-bubble-body");
    const copyButton = bubble.querySelector(".lexilens-copy-btn");
    const polishButton = bubble.querySelector(".lexilens-ai-polish-btn");
    const sourceSnippet = text.slice(0, 300) + (text.length > 300 ? "…" : "");

    renderPassage(body, {
      badge: "⚡ 即時快譯",
      source: sourceSnippet,
      loading: "正在為您翻譯..."
    });

    if (copyButton) copyButton.disabled = true;
    if (polishButton) polishButton.disabled = true;

    try {
      const response = await fetch(`http://127.0.0.1:17625/translate-fast?text=${encodeURIComponent(text)}`, {
        method: "GET",
        cache: "no-store"
      });
      const result = await response.json();

      if (response.ok && result.status === "translated" && result.translation) {
        renderPassage(body, {
          badge: "⚡ 即時快譯",
          source: sourceSnippet,
          translation: result.translation
        });
        bubble.dataset.translation = result.translation;
        if (copyButton) copyButton.disabled = false;
        if (polishButton) polishButton.disabled = false;
      } else {
        renderPassage(body, {
          badge: "⚡ 即時快譯",
          source: sourceSnippet,
          error: "無法取得即時翻譯，可點擊下方「AI 精修」重試。"
        });
        if (polishButton) polishButton.disabled = false;
      }
    } catch {
      body.innerHTML = `
        <div class="lexilens-empty">LexiLens App 尚未連線</div>
        <div class="lexilens-muted">請先開啟 LexiLens 應用程式，即可進行即時與 AI 翻譯。</div>
      `;
    }
  }

  function showBubble(text, rect) {
    const query = normalizeText(text);
    if (!query || query.length > 2500) {
      removeBubble();
      return;
    }

    removeBubble();
    pendingSelection = null;

    const isPassage = isPassageSelection(query);
    const bubble = document.createElement("div");
    bubble.id = bubbleId;
    if (isPassage) {
      bubble.classList.add("is-passage");
    }
    bubble.setAttribute("role", "dialog");

    if (isPassage) {
      bubble.innerHTML = `
        <div class="lexilens-bubble-title">LexiLens</div>
        <div class="lexilens-bubble-body">
          <div class="lexilens-loading">翻譯中...</div>
        </div>
        <div class="lexilens-bubble-actions">
          <button type="button" class="lexilens-ai-polish-btn">✨ AI 精修</button>
          <button type="button" class="lexilens-copy-btn">複製譯文</button>
          <button type="button" class="lexilens-speak" aria-label="播放發音" title="播放發音">
            <svg viewBox="0 0 24 24" aria-hidden="true">
              <path d="M11 5 6.5 9H3v6h3.5L11 19V5Z"></path>
              <path d="M15.5 8.5a5 5 0 0 1 0 7"></path>
              <path d="M18.5 5.5a9 9 0 0 1 0 13"></path>
            </svg>
          </button>
          <button type="button" class="lexilens-secondary">關閉</button>
        </div>
        <div class="lexilens-action-status" aria-live="polite"></div>
      `;
      bubble.dataset.query = query;
      const copyBtn = bubble.querySelector(".lexilens-copy-btn");
      copyBtn.addEventListener("pointerdown", async (event) => {
        event.preventDefault();
        event.stopPropagation();
        const translation = bubble.dataset.translation || "";
        if (translation) {
          try {
            await navigator.clipboard.writeText(translation);
            copyBtn.textContent = "已複製！";
            window.setTimeout(() => { copyBtn.textContent = "複製譯文"; }, 1500);
          } catch {}
        }
      });
      const polishBtn = bubble.querySelector(".lexilens-ai-polish-btn");
      polishBtn.addEventListener("pointerdown", async (event) => {
        event.preventDefault();
        event.stopPropagation();
        if (polishBtn.disabled) return;
        polishBtn.disabled = true;
        polishBtn.textContent = "✨ 精修中...";
        try {
          const response = await fetch(`http://127.0.0.1:17625/translate?text=${encodeURIComponent(query)}`, {
            method: "GET",
            cache: "no-store"
          });
          const result = await response.json();
          if (response.ok && result.status === "translated" && result.translation) {
            const badge = bubble.querySelector(".lexilens-passage-badge");
            if (badge) badge.textContent = `✨ AI 精修 (${result.provider || "本機 AI"})`;
            const transEl = bubble.querySelector(".lexilens-passage-translation");
            if (transEl) transEl.textContent = result.translation;
            bubble.dataset.translation = result.translation;
            polishBtn.textContent = "✅ 已精修";
          } else {
            polishBtn.textContent = "精修失敗";
            window.setTimeout(() => { polishBtn.textContent = "✨ AI 精修"; polishBtn.disabled = false; }, 2000);
          }
        } catch {
          polishBtn.textContent = "連線失敗";
          window.setTimeout(() => { polishBtn.textContent = "✨ AI 精修"; polishBtn.disabled = false; }, 2000);
        }
      });
      bubble.querySelector(".lexilens-speak").addEventListener("pointerdown", (event) => {
        event.preventDefault();
        event.stopPropagation();
        speakInLexiLens(bubble);
      });
      bubble.querySelector(".lexilens-secondary").addEventListener("pointerdown", (event) => {
        event.preventDefault();
        event.stopPropagation();
        pendingSelection = null;
        removeBubble();
      });

      bubble.style.visibility = "hidden";
      bubble.style.top = "0px";
      bubble.style.left = "0px";
      const shadow = ensureShadowRoot();
      shadow.appendChild(bubble);
      positionBubble(bubble, rect);
      bubble.style.visibility = "visible";
      translateInline(query, bubble);
    } else {
      bubble.innerHTML = `
        <div class="lexilens-bubble-title">LexiLens</div>
        <div class="lexilens-word-row">
          <div class="lexilens-bubble-word"></div>
          <button type="button" class="lexilens-speak" aria-label="播放發音" title="播放發音">
            <svg viewBox="0 0 24 24" aria-hidden="true">
              <path d="M11 5 6.5 9H3v6h3.5L11 19V5Z"></path>
              <path d="M15.5 8.5a5 5 0 0 1 0 7"></path>
              <path d="M18.5 5.5a9 9 0 0 1 0 13"></path>
            </svg>
          </button>
        </div>
        <div class="lexilens-bubble-body">
          <div class="lexilens-loading">查詢中...</div>
        </div>
        <div class="lexilens-bubble-actions">
          <button type="button" class="lexilens-save">儲存</button>
          <button type="button" class="lexilens-primary">詳細資訊</button>
          <button type="button" class="lexilens-secondary">關閉</button>
        </div>
        <div class="lexilens-action-status" aria-live="polite"></div>
      `;

      setBubbleQuery(bubble, query);
      bubble.querySelector(".lexilens-speak").addEventListener("pointerdown", (event) => {
        event.preventDefault();
        event.stopPropagation();
        speakInLexiLens(bubble);
      });
      bubble.querySelector(".lexilens-save").addEventListener("pointerdown", (event) => {
        event.preventDefault();
        event.stopPropagation();
        saveInLexiLens(bubble);
      });
      bubble.querySelector(".lexilens-primary").addEventListener("pointerdown", (event) => {
        event.preventDefault();
        event.stopPropagation();
        openInLexiLens(bubble.dataset.query || query);
      });
      bubble.querySelector(".lexilens-secondary").addEventListener("pointerdown", (event) => {
        event.preventDefault();
        event.stopPropagation();
        pendingSelection = null;
        removeBubble();
      });

      bubble.style.visibility = "hidden";
      bubble.style.top = "0px";
      bubble.style.left = "0px";
      const shadow = ensureShadowRoot();
      shadow.appendChild(bubble);
      positionBubble(bubble, rect);
      bubble.style.visibility = "visible";
      lookupInline(query, bubble);
    }
  }

  document.addEventListener("mouseup", (event) => {
    window.setTimeout(async () => {
      const text = selectedText();
      if (!text) {
        return;
      }
      const rect = selectionAnchorRect();
      if (!rect) {
        return;
      }

      const mode = await webSelectionTriggerMode();
      if (mode === "controlKey" && !event.ctrlKey) {
        rememberPendingSelection(text, rect);
        removeBubble();
        return;
      }

      showBubble(text, rect);
    }, 0);
  }, true);

  document.addEventListener("dblclick", (event) => {
    window.setTimeout(async () => {
      if (!(await shouldShowForSelection(event))) {
        removeBubble();
        return;
      }

      const text = selectedText() || wordAtPoint(event.clientX, event.clientY);
      if (!text) {
        return;
      }
      showBubble(text, {
        top: event.clientY,
        left: event.clientX,
        width: 1,
        height: 1
      });
    });
  }, true);

  function showPendingSelectionIfReady() {
    if (!pendingSelection) {
      return;
    }

    const text = selectedText() || pendingSelection.text;
    const rect = selectionAnchorRect() || pendingSelection.rect;
    if (text && rect) {
      showBubble(text, rect);
    }
  }

  document.addEventListener("keydown", (event) => {
    if (event.key === "Escape") {
      pendingSelection = null;
      removeBubble();
    }

    if (event.key === "Control" || event.ctrlKey) {
      showPendingSelectionIfReady();
    }
  }, true);

  document.addEventListener("keyup", (event) => {
    if (event.key === "Control" || event.ctrlKey) {
      showPendingSelectionIfReady();
    }
  }, true);

  document.addEventListener("mousedown", (event) => {
    const host = document.getElementById(hostId);
    if (host) {
      const path = event.composedPath ? event.composedPath() : [];
      if (path.includes(host)) {
        return;
      }
    }
    removeBubble();
    pendingSelection = null;
  }, true);

  pingLexiLens();
  window.setInterval(pingLexiLens, 15000);
  document.addEventListener("visibilitychange", () => {
    if (!document.hidden) {
      pingLexiLens();
    }
  });
})();
