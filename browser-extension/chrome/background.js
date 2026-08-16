const lexilensExtensionVersion = "0.1.19";

function pingLexiLens() {
  fetch(`http://127.0.0.1:17625/extension-ping?version=${encodeURIComponent(lexilensExtensionVersion)}`, {
    method: "GET",
    cache: "no-store"
  }).catch(() => {});
}

function scheduleHeartbeat() {
  chrome.alarms.create("lexilens-heartbeat", { periodInMinutes: 0.25 });
}

pingLexiLens();
scheduleHeartbeat();

chrome.runtime.onInstalled.addListener(() => {
  pingLexiLens();
  scheduleHeartbeat();
});

chrome.runtime.onStartup.addListener(() => {
  pingLexiLens();
  scheduleHeartbeat();
});

chrome.alarms.onAlarm.addListener((alarm) => {
  if (alarm.name === "lexilens-heartbeat") {
    pingLexiLens();
  }
});

chrome.runtime.onMessage.addListener((message, sender) => {
  if (!message || message.type !== "LEXILENS_LOOKUP") {
    return;
  }

  const text = typeof message.text === "string" ? message.text.trim() : "";
  if (!text) {
    return;
  }

  const url = `lexilens://lookup?source=chrome-extension-background&text=${encodeURIComponent(text)}&nonce=${Date.now()}`;
  chrome.tabs.create({ url, active: false }, (tab) => {
    if (!tab?.id) {
      return;
    }
    setTimeout(() => {
      chrome.tabs.remove(tab.id, () => {});
    }, 1200);
  });
});
