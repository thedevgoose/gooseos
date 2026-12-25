#!/usr/bin/env python3
"""Discord mic bridge for the GooseOS bar (DiscordMic.qml runs this).

Talks to the Discord desktop app over its local RPC socket, using the real
Discord mute/deafen, so Discord and everyone in the call see you muted.

  stdout: one JSON line per state change, e.g.
          {"status": "ready", "mute": false, "deaf": false, "speaking": true, "channel": "General"}
          status is one of: setup | off | auth | error | ready
  stdin:  one command per line: toggle-mute | toggle-deaf | mute | unmute

One-time setup (run in a terminal):  python3 ~/.config/quickshell/discord-mic.py setup
Credentials and tokens live in ~/.local/state/gooseos/discord-mic.json (mode 600),
outside the dotfiles repo.
"""
import getpass
import json
import os
import selectors
import socket
import struct
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import uuid

STATE_FILE = os.path.join(
    os.environ.get("XDG_STATE_HOME") or os.path.expanduser("~/.local/state"),
    "gooseos", "discord-mic.json")
REDIRECT_URI = "http://localhost"
SCOPES = ["rpc", "rpc.voice.read", "rpc.voice.write"]
TOKEN_URL = "https://discord.com/api/v10/oauth2/token"
SPEAK_EVENTS = ("SPEAKING_START", "SPEAKING_STOP")

OP_HANDSHAKE, OP_FRAME, OP_CLOSE, OP_PING, OP_PONG = 0, 1, 2, 3, 4


LAST_STATUS = None


def emit(**kw):
    global LAST_STATUS
    LAST_STATUS = kw.get("status")
    print(json.dumps(kw), flush=True)


def load_cfg():
    try:
        with open(STATE_FILE) as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


def save_cfg(cfg):
    os.makedirs(os.path.dirname(STATE_FILE), mode=0o700, exist_ok=True)
    tmp = STATE_FILE + ".tmp"
    fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w") as f:
        json.dump(cfg, f, indent=2)
    os.replace(tmp, STATE_FILE)


def token_request(cfg, **fields):
    """Exchange an auth code / refresh token for an access token, and save it."""
    body = urllib.parse.urlencode({
        "client_id": cfg["client_id"],
        "client_secret": cfg["client_secret"],
        **fields,
    }).encode()
    req = urllib.request.Request(TOKEN_URL, data=body, headers={
        "Content-Type": "application/x-www-form-urlencoded",
        "User-Agent": "gooseos-discord-mic/1.0",
    })
    with urllib.request.urlopen(req, timeout=15) as r:
        tok = json.load(r)
    cfg["access_token"] = tok["access_token"]
    cfg["refresh_token"] = tok.get("refresh_token", cfg.get("refresh_token"))
    cfg["expires_at"] = time.time() + int(tok.get("expires_in", 0))
    save_cfg(cfg)


class RPCError(Exception):
    pass


class Discord:
    """One connection to the local Discord client's IPC socket."""

    def __init__(self, client_id):
        base = os.environ.get("XDG_RUNTIME_DIR") or "/tmp"
        self.sock = None
        for i in range(10):
            s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
            try:
                s.connect(f"{base}/discord-ipc-{i}")
                self.sock = s
                break
            except OSError:
                s.close()
        if self.sock is None:
            raise ConnectionError("Discord is not running")
        self.buf = b""
        self.events = []          # events that arrived while we waited for a reply
        self._send(OP_HANDSHAKE, {"v": 1, "client_id": client_id})
        try:
            msg = self._recv()
        except ConnectionError as e:   # Discord is up but rejected us (e.g. bad client ID)
            self.close()
            raise RPCError(str(e))
        if msg.get("evt") != "READY":
            raise ConnectionError(msg.get("message", "handshake failed"))
        self.user_id = msg["data"]["user"]["id"]

    def close(self):
        try:
            self.sock.close()
        except OSError:
            pass

    def _send(self, op, payload):
        data = json.dumps(payload).encode()
        self.sock.sendall(struct.pack("<II", op, len(data)) + data)

    def _fill(self, n):
        while len(self.buf) < n:
            chunk = self.sock.recv(65536)
            if not chunk:
                raise ConnectionError("Discord closed the connection")
            self.buf += chunk

    def has_frame(self):
        """True if a whole frame is already buffered (select() won't see it)."""
        if len(self.buf) < 8:
            return False
        _, n = struct.unpack("<II", self.buf[:8])
        return len(self.buf) >= 8 + n

    def _recv(self):
        while True:
            self._fill(8)
            op, n = struct.unpack("<II", self.buf[:8])
            self._fill(8 + n)
            msg = json.loads(self.buf[8:8 + n])
            self.buf = self.buf[8 + n:]
            if op == OP_PING:
                self._send(OP_PONG, msg)
                continue
            if op == OP_CLOSE:
                raise ConnectionError(msg.get("message", "Discord closed the connection"))
            return msg

    def call(self, cmd, args=None, evt=None):
        nonce = str(uuid.uuid4())
        payload = {"cmd": cmd, "args": args or {}, "nonce": nonce}
        if evt:
            payload["evt"] = evt
        self._send(OP_FRAME, payload)
        while True:
            msg = self._recv()
            if msg.get("nonce") == nonce:
                if msg.get("evt") == "ERROR":
                    raise RPCError((msg.get("data") or {}).get("message", "RPC error"))
                return msg.get("data")
            self.events.append(msg)

    def next_event(self):
        if self.events:
            return self.events.pop(0)
        return self._recv()


class Stdin:
    """Non-blocking line reader for commands from Quickshell."""

    def __init__(self):
        self.fd = sys.stdin.fileno()
        os.set_blocking(self.fd, False)
        self.buf = b""
        self.eof = False

    def lines(self):
        try:
            chunk = os.read(self.fd, 4096)
        except BlockingIOError:
            return []
        if not chunk:
            self.eof = True
            return []
        self.buf += chunk
        *done, self.buf = self.buf.split(b"\n")
        return [l.decode().strip() for l in done if l.strip()]


def authenticate(d, cfg):
    if cfg.get("access_token"):
        # refresh a day before expiry
        if cfg.get("refresh_token") and cfg.get("expires_at", 0) - time.time() < 86400:
            try:
                token_request(cfg, grant_type="refresh_token", refresh_token=cfg["refresh_token"])
            except urllib.error.HTTPError:
                cfg.pop("access_token", None)     # refresh token rejected: re-authorize
            except OSError:
                pass                              # offline: try the old token anyway
        if cfg.get("access_token"):
            try:
                d.call("AUTHENTICATE", {"access_token": cfg["access_token"]})
                return
            except RPCError:
                cfg.pop("access_token", None)

    emit(status="auth")   # Discord now shows an "Authorize" popup
    code = d.call("AUTHORIZE", {"client_id": cfg["client_id"], "scopes": SCOPES})["code"]
    token_request(cfg, grant_type="authorization_code", code=code, redirect_uri=REDIRECT_URI)
    d.call("AUTHENTICATE", {"access_token": cfg["access_token"]})


def session(cfg, stdin, sel):
    """Run until Discord goes away. Returns normally only when stdin closes."""
    d = Discord(cfg["client_id"])
    try:
        authenticate(d, cfg)
        st = {"mute": False, "deaf": False, "speaking": False, "channel": ""}
        chan = {"id": None}

        def show():
            emit(status="ready", **st)

        def set_voice(v):
            # updates can be partial: only change what Discord actually sent
            for k in ("mute", "deaf"):
                if v and k in v:
                    st[k] = bool(v[k])

        def join(ch):
            if chan["id"]:
                for e in SPEAK_EVENTS:
                    try:
                        d.call("UNSUBSCRIBE", {"channel_id": chan["id"]}, evt=e)
                    except RPCError:
                        pass
            chan["id"] = ch.get("id") if ch else None
            st["channel"] = (ch.get("name") or "") if ch else ""
            st["speaking"] = False
            if chan["id"]:
                for e in SPEAK_EVENTS:
                    d.call("SUBSCRIBE", {"channel_id": chan["id"]}, evt=e)

        set_voice(d.call("GET_VOICE_SETTINGS"))
        d.call("SUBSCRIBE", evt="VOICE_SETTINGS_UPDATE")
        d.call("SUBSCRIBE", evt="VOICE_CHANNEL_SELECT")
        join(d.call("GET_SELECTED_VOICE_CHANNEL"))
        show()

        def handle(msg):
            evt, data = msg.get("evt"), msg.get("data") or {}
            if evt == "VOICE_SETTINGS_UPDATE":
                set_voice(data)
            elif evt == "VOICE_CHANNEL_SELECT":
                join(d.call("GET_SELECTED_VOICE_CHANNEL") if data.get("channel_id") else None)
            elif evt in SPEAK_EVENTS and data.get("user_id") == d.user_id:
                st["speaking"] = evt == "SPEAKING_START"
            else:
                return
            show()

        def command(cmd):
            if cmd == "toggle-mute":
                # unmuting while deafened also undeafens, like the Discord client
                args = {"mute": False, "deaf": False} if st["deaf"] else {"mute": not st["mute"]}
            elif cmd == "toggle-deaf":
                args = {"deaf": not st["deaf"]}
            elif cmd in ("mute", "unmute"):
                args = {"mute": cmd == "mute"}
            else:
                return
            set_voice(d.call("SET_VOICE_SETTINGS", args))
            show()

        sel.register(d.sock, selectors.EVENT_READ, "discord")
        try:
            while True:
                while d.events or d.has_frame():
                    handle(d.next_event())
                for key, _ in sel.select():
                    if key.data == "stdin":
                        for cmd in stdin.lines():
                            command(cmd)
                        if stdin.eof:
                            return
                    else:
                        handle(d.next_event())
        finally:
            sel.unregister(d.sock)
    finally:
        d.close()


def wait(stdin, sel, seconds):
    """Sleep, but notice if Quickshell went away. Commands are dropped."""
    end = time.time() + seconds
    while not stdin.eof and time.time() < end:
        if sel.select(timeout=max(0, end - time.time())):
            stdin.lines()


def run():
    stdin = Stdin()
    sel = selectors.DefaultSelector()
    sel.register(stdin.fd, selectors.EVENT_READ, "stdin")
    while not stdin.eof:
        cfg = load_cfg()
        if not (cfg.get("client_id") and cfg.get("client_secret")):
            if LAST_STATUS != "setup":
                emit(status="setup")
            wait(stdin, sel, 5)
            continue
        try:
            session(cfg, stdin, sel)
            return
        except (ConnectionError, OSError) as e:
            if LAST_STATUS != "off":
                emit(status="off", error=str(e))
            wait(stdin, sel, 5)
        except (RPCError, KeyError, ValueError) as e:
            # e.g. "Authorize" was declined, or bad client secret; don't re-prompt right away
            emit(status="error", error=str(e))
            wait(stdin, sel, 60)


def setup():
    print(__doc__.split("\n\n")[0])
    print("""
1. Go to https://discord.com/developers/applications and click "New Application"
   (any name, e.g. "GooseOS Bar").
2. Open "OAuth2" in the sidebar:
     - copy the Client ID
     - click "Reset Secret" and copy the Client Secret
     - under Redirects, add:  http://localhost   then Save Changes
""")
    cid = input("Client ID: ").strip()
    secret = getpass.getpass("Client Secret (input hidden): ").strip()
    if not (cid.isdigit() and secret):
        sys.exit("That doesn't look right; nothing saved.")
    save_cfg({"client_id": cid, "client_secret": secret})
    print(f"\nSaved to {STATE_FILE}.")
    print("Within a few seconds Discord will pop up an \"Authorize\" window. Click Authorize,")
    print("and the bar's MIC button will switch to LIVE / MUTED.")


if __name__ == "__main__":
    if sys.argv[1:] == ["setup"]:
        setup()
    else:
        try:
            run()
        except KeyboardInterrupt:
            pass
