// Kanaf sign-in with passkeys.
// The server sends options as JSON, with binary values written as base64url text.
// The browser API wants real bytes, so these helpers convert back and forth.

const T = JSON.parse(document.getElementById("i18n").textContent).text;
const message = document.getElementById("message");

// Where to go after signing in: a page on this site only (the server already checked it).
const requested = document.querySelector("main").dataset.next || "/";
const nextPage = requested.startsWith("/") && !requested.startsWith("//") ? requested : "/";

function show(text) {
  message.textContent = text;
  message.hidden = false;
}

function toBytes(base64url) {
  const base64 = base64url.replace(/-/g, "+").replace(/_/g, "/");
  const padded = base64 + "=".repeat((4 - (base64.length % 4)) % 4);
  return Uint8Array.from(atob(padded), (c) => c.charCodeAt(0));
}

function toBase64url(buffer) {
  const text = String.fromCharCode(...new Uint8Array(buffer));
  return btoa(text).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

async function post(url, body) {
  const response = await fetch(url, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(body ?? {}),
  });
  const data = await response.json();
  if (!response.ok) throw new Error(data.error || T.something_wrong);
  return data;
}

// ---------- Sign in with an existing passkey ----------
document.getElementById("sign-in").addEventListener("click", async () => {
  try {
    const options = await post("/passkey/login/options");
    options.challenge = toBytes(options.challenge);
    (options.allowCredentials || []).forEach((c) => (c.id = toBytes(c.id)));

    const credential = await navigator.credentials.get({ publicKey: options });
    const r = credential.response;
    await post("/passkey/login/verify", {
      id: credential.id,
      rawId: toBase64url(credential.rawId),
      type: credential.type,
      response: {
        clientDataJSON: toBase64url(r.clientDataJSON),
        authenticatorData: toBase64url(r.authenticatorData),
        signature: toBase64url(r.signature),
        userHandle: r.userHandle ? toBase64url(r.userHandle) : null,
      },
      clientExtensionResults: {},
    });
    location.href = nextPage;
  } catch (error) {
    if (error.name === "NotAllowedError") return show(T.signin_cancelled);
    show(error.message);
  }
});

// ---------- Create a passkey on this device ----------
document.getElementById("setup")?.addEventListener("submit", async (event) => {
  event.preventDefault();
  const form = new FormData(event.target);
  try {
    const options = await post("/passkey/register/options", {
      player: form.get("player"),
      setup_code: form.get("setup_code"),
      guest_name: form.get("guest_name") || "",
    });
    options.challenge = toBytes(options.challenge);
    options.user.id = toBytes(options.user.id);
    (options.excludeCredentials || []).forEach((c) => (c.id = toBytes(c.id)));

    const credential = await navigator.credentials.create({ publicKey: options });
    const r = credential.response;
    await post("/passkey/register/verify", {
      id: credential.id,
      rawId: toBase64url(credential.rawId),
      type: credential.type,
      response: {
        clientDataJSON: toBase64url(r.clientDataJSON),
        attestationObject: toBase64url(r.attestationObject),
        transports: r.getTransports ? r.getTransports() : [],
      },
      clientExtensionResults: {},
    });
    location.href = nextPage;
  } catch (error) {
    if (error.name === "InvalidStateError") return show(T.device_has_passkey);
    if (error.name === "NotAllowedError") return show(T.setup_cancelled);
    show(error.message);
  }
});
