#!/usr/bin/env python3
"""Validate all examples in temporary project copies, using a stock Godot editor."""
import json
import os
from pathlib import Path
import re
import shutil
import socket
import subprocess as sp
import tempfile
import time

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GODOT = shutil.which(os.getenv("GODOT","godot"))
if not GODOT:
    raise SystemExit("Set GODOT to the 4.7.2 Godot editor executable")
GODOT = str(Path(GODOT).resolve())


def launch(path, *args, must=None, error=None):
    command = [GODOT,"--headless","--path",str(path),*args]
    p = sp.run(command, stdout=sp.PIPE, stderr=sp.STDOUT, text=True, timeout=75)
    output = re.sub(r"\x1b\[[0-9;]*m", "", p.stdout)
    if error:
        if p.returncode < 0 or error not in output:
            raise RuntimeError(f"Missing expected diagnostic {error}: {output}")
        print("PASS expected", error)
    elif p.returncode or "ERROR:" in output or "FAIL " in output or (must and must not in output):
        raise RuntimeError(f"Failed {command}, exit {p.returncode}: {output[-3000:]}")
    else:
        if path.name == "FirstScene" and must == "CHECKS ":
            if "Kite angle 45" not in output:
                raise AssertionError(f"Missing GDScript print: {output}")
            print("PASS GDScript printed kite angle")
        for line in output.splitlines():
            if line.startswith(("PASS ","CHECKS ")):
                print(line)


def script(project, name, marker):
    launch(project,"--fixed-fps","60","--script",str(HERE / name),must=marker)


def completion(path):
    # Local editor language server only. Use an ephemeral port to avoid disturbing
    # an existing editor's LSP, wait for readiness, then use standard LSP requests.
    with socket.socket() as sock:
        sock.bind(("127.0.0.1",0))
        port = sock.getsockname()[1]
    logfile = path.parent / "language.log"
    with logfile.open("w") as out:
        proc = sp.Popen([GODOT,"--headless","--editor","--path",str(path),"--lsp-port",str(port)],
                        stdout=out,stderr=sp.STDOUT)
        try:
            for _ in range(250):
                try:
                    conn = socket.create_connection(("127.0.0.1",port),timeout=1)
                    break
                except ConnectionRefusedError:
                    if proc.poll() is not None:
                        raise RuntimeError(logfile.read_text())
                    time.sleep(0.1)
            else:
                raise RuntimeError(f"LSP failed to start: {logfile.read_text()}")
            with conn, conn.makefile("rb") as stream:
                conn.settimeout(25)
                def call(method, params, rid=None):
                    request = dict(jsonrpc="2.0",method=method,params=params)
                    if rid is not None:
                        request["id"]=rid
                    payload = json.dumps(request).encode()
                    conn.sendall(f"Content-Length: {len(payload)}\r\n\r\n".encode()+payload)
                    if rid is None:
                        return
                    while True:
                        size = None
                        while True:
                            header = stream.readline()
                            if not header:
                                raise EOFError("LSP connection closed")
                            if header == b"\r\n":
                                break
                            if header.lower().startswith(b"content-length:"):
                                size = int(header.split(b":")[1])
                        if size is None:
                            raise ValueError("Missing response length")
                        message = json.loads(stream.read(size))
                        if message.get("id")==rid:
                            return message["result"]
                call("initialize",dict(rootUri=path.as_uri(),rootPath=str(path),capabilities={}),1)
                call("initialized",{})
                uri = (path/"completion.gd").as_uri()
                text = "extends Node2D\nfunc inspect():\n\tself."
                call("textDocument/didOpen",dict(textDocument=dict(uri=uri,languageId="gdscript",version=1,text=text)))
                items = call("textDocument/completion",dict(textDocument=dict(uri=uri),position=dict(line=2,character=6),context=dict(triggerKind=2,triggerCharacter=".")),2)
                labels = {obj["label"] for obj in items}
                if "position" not in labels:
                    raise AssertionError(f"Missing Node2D.position in suggestions: {sorted(labels)[:8]}")
                print("PASS GDScript language server completed Node2D.position")
        finally:
            if proc.poll() is None:
                proc.terminate()
                proc.wait(timeout=10)


def probe(path):
    plugin_dir = path/"addons/probe"
    plugin_dir.mkdir(parents=True)
    shutil.copy(HERE/"probe.gd",plugin_dir)
    shutil.copy(HERE/"ready.gd",plugin_dir)
    (plugin_dir/"plugin.cfg").write_text('[plugin]\nname="Scene probe"\nauthor="Harbor"\ndescription="Scene probe"\nversion="1"\nscript="probe.gd"\n')
    config = path/"project.godot"
    original = config.read_text()
    config.write_text(original+'\n[editor]\nrun/main_run_args="--headless"\n[autoload]\nSceneWitness="*res://addons/probe/ready.gd"\n[editor_plugins]\nenabled=PackedStringArray("res://addons/probe/plugin.cfg")\n')
    launch(path,"--editor","--quit-after","5000",must="PASS Desktop Play/Stop custom")
    config.write_text(original)
    shutil.rmtree(plugin_dir)


def main():
    version = sp.check_output([GODOT,"--version"],text=True).strip()
    if not version.startswith("4.7.2."):
        raise ValueError(f"Expected 4.7.2. Got {version}")
    print(version)
    with tempfile.TemporaryDirectory(prefix="harbor_") as folder:
        temp = Path(folder)
        for key in ("XDG_CONFIG_HOME","XDG_CACHE_HOME","XDG_DATA_HOME"):
            os.environ[key] = str(temp / key)
        for name in ("Skyline","Sparring","Observatory","FirstScene"):
            print(">>",name,flush=True)
            dest = temp / name
            shutil.copytree(ROOT/"Examples"/name,dest,ignore=shutil.ignore_patterns(".godot"))
            if name=="FirstScene":
                for index in range(8):
                    shutil.copy(dest/"kite.svg",dest/f"extra_{index}.svg")
            launch(dest,"--import")
            launch(dest,"--fixed-fps","60","--quit-after","10")
            if name=="FirstScene":
                probe(dest)
            script(dest,"suite.gd","CHECKS ")
            if name=="Skyline":
                script(dest,"stability.gd","PASS 40 ")
            if name=="FirstScene":
                script(dest,"reopen.gd","PASS reopened")
                completion(dest)
                # Never ship deliberately broken scripts in the playable example.
                (dest/"syntax.gd").write_text("extends SceneTree\nfunc invalid(:\n")
                launch(dest,"--check-only","--script","syntax.gd",error="Parse Error")
                (dest/"bounds.gd").write_text("extends SceneTree\nfunc _initialize():\n\tvar a = []\n\tprint(a[5])\n")
                launch(dest,"--quit-after","3","--script","bounds.gd",error="Invalid access of index")
    print("All automated project checks passed.")


if __name__ == "__main__":
    main()
