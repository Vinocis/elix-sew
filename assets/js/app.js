// If you want to use Phoenix channels, run `mix help phx.gen.channel`
// to get started and then uncomment the line below.
// import "./user_socket.js"

// You can include dependencies in two ways.
//
// The simplest option is to put them in assets/vendor and
// import them using relative paths:
//
//     import "../vendor/some-package.js"
//
// Alternatively, you can `npm install some-package --prefix assets` and import
// them using a path starting with the package name:
//
//     import "some-package"
//
// If you have dependencies that try to import CSS, esbuild will generate a separate `app.css` file.
// To load it, simply add a second `<link>` to your `root.html.heex` file.

// Include phoenix_html to handle method=PUT/DELETE in forms and buttons.
import "phoenix_html"
// Establish Phoenix Socket and LiveView configuration.
import {Socket} from "phoenix"
import {LiveSocket} from "phoenix_live_view"
import {hooks as colocatedHooks} from "phoenix-colocated/elix_sew"
import topbar from "../vendor/topbar"
import { createPlayerHook } from "membrane_webrtc_plugin";

let Hooks = {};
const iceServers = [{urls: "stun:stun.l.google.com:19302"}];
Hooks.Player = createPlayerHook(iceServers);
Hooks.PlayerController = {
  mounted() {
    const video = document.getElementById("player");
    if (!video) return;

    let ended = false;
    let recorder = null;
    let chunks = [];
    this.cachedUrl = null;

    const pickMime = () => {
      const candidates = [
        "video/webm;codecs=vp9,opus",
        "video/webm;codecs=vp8,opus",
        "video/webm"
      ];
      for (const m of candidates) {
        if (window.MediaRecorder && MediaRecorder.isTypeSupported(m)) return m;
      }
      return "";
    };

    const startRecorderIfNeeded = () => {
      if (recorder || !video.srcObject) return;
      try {
        const mimeType = pickMime();
        recorder = new MediaRecorder(video.srcObject, mimeType ? { mimeType } : {});
        recorder.ondataavailable = e => { if (e.data && e.data.size > 0) chunks.push(e.data); };
        recorder.onstop = () => {
          try {
            const type = recorder.mimeType || "video/webm";
            const blob = new Blob(chunks, { type });
            chunks = [];
            if (this.cachedUrl) URL.revokeObjectURL(this.cachedUrl);
            this.cachedUrl = URL.createObjectURL(blob);
          } catch (_) {}
        };
        recorder.start();
      } catch (_) {}
    };

    // Start once remote stream actually plays
    video.addEventListener("playing", startRecorderIfNeeded, { once: true });

    // Allow audio when user interacts with the player
    const unlockAudio = () => {
      try { video.muted = false; } catch (_) {}
      video.removeEventListener("click", unlockAudio);
      video.removeEventListener("keydown", unlockAudio);
    };
    video.addEventListener("click", unlockAudio);
    video.addEventListener("keydown", unlockAudio);

    // Server tells us to stop at EOS and switch to a plain <video> with cached Blob
    this.handleEvent("stop-player", ({ id }) => {
      const v = document.getElementById(id);
      const wrapper = document.getElementById("player-wrapper");
      if (!v || !wrapper) return;

      const finalize = () => {
        v.loop = false;
        v.pause();
        v.srcObject = null;
        v.removeAttribute("src");
        // Replace the Player-managed <video> (with hooks) by a plain <video>
        wrapper.innerHTML = '<video id="player" controls></video>';
        const nv = document.getElementById("player");
        if (this.cachedUrl) {
          nv.src = this.cachedUrl;
          nv.load();
        }
        ended = true;
      };

      try {
        if (recorder && recorder.state !== "inactive") {
          recorder.addEventListener("stop", finalize, { once: true });
          recorder.stop();
        } else {
          finalize();
        }
      } catch (_) {
        finalize();
      }
    });

    video.addEventListener("ended", () => { ended = true; });

    // On user play after end
    video.addEventListener("play", (e) => {
      if (!ended) return;
      if (this.cachedUrl) {
        // Play from memory with seek bar support
        e.preventDefault();
        video.srcObject = null;
        video.src = this.cachedUrl;
        video.load();
        video.play().catch(() => {});
        ended = false;
      } else {
        // Fallback: ask server to replay
        e.preventDefault();
        this.pushEvent("replay", {});
        ended = false;
      }
    });
  }
};

const csrfToken = document.querySelector("meta[name='csrf-token']").getAttribute("content")
const liveSocket = new LiveSocket("/live", Socket, {
  longPollFallbackMs: 2500,
  params: {_csrf_token: csrfToken},
  hooks: {...colocatedHooks, ...Hooks},
})

// Show progress bar on live navigation and form submits
topbar.config({barColors: {0: "#29d"}, shadowColor: "rgba(0, 0, 0, .3)"})
window.addEventListener("phx:page-loading-start", _info => topbar.show(300))
window.addEventListener("phx:page-loading-stop", _info => topbar.hide())

// connect if there are any LiveViews on the page
liveSocket.connect()

// expose liveSocket on window for web console debug logs and latency simulation:
// >> liveSocket.enableDebug()
// >> liveSocket.enableLatencySim(1000)  // enabled for duration of browser session
// >> liveSocket.disableLatencySim()
window.liveSocket = liveSocket

// The lines below enable quality of life phoenix_live_reload
// development features:
//
//     1. stream server logs to the browser console
//     2. click on elements to jump to their definitions in your code editor
//
if (process.env.NODE_ENV === "development") {
  window.addEventListener("phx:live_reload:attached", ({detail: reloader}) => {
    // Enable server log streaming to client.
    // Disable with reloader.disableServerLogs()
    reloader.enableServerLogs()

    // Open configured PLUG_EDITOR at file:line of the clicked element's HEEx component
    //
    //   * click with "c" key pressed to open at caller location
    //   * click with "d" key pressed to open at function component definition location
    let keyDown
    window.addEventListener("keydown", e => keyDown = e.key)
    window.addEventListener("keyup", e => keyDown = null)
    window.addEventListener("click", e => {
      if(keyDown === "c"){
        e.preventDefault()
        e.stopImmediatePropagation()
        reloader.openEditorAtCaller(e.target)
      } else if(keyDown === "d"){
        e.preventDefault()
        e.stopImmediatePropagation()
        reloader.openEditorAtDef(e.target)
      }
    }, true)

    window.liveReloader = reloader
  })
}

