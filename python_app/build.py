"""Native Windows/macOS distributions. Run validation on the build platform."""
import hashlib
import argparse
import importlib.metadata as metadata
import json
import os
import platform
import shutil
import subprocess
import sys
from datetime import datetime
from pathlib import Path
import numpy as np
from threadpoolctl import threadpool_limits
from core import VERSION, Config, simulate

ROOT=Path(__file__).resolve().parent


def run(command,log,env=None):
    with log.open("w",encoding="utf-8") as stream:
        result=subprocess.run(command,cwd=ROOT,stdout=stream,stderr=subprocess.STDOUT,env=env)
    if result.returncode:
        raise RuntimeError(f"Command failed ({result.returncode}); inspect {log}")


def licenses(destination):
    destination.mkdir(parents=True,exist_ok=True)
    packages=[]
    for dist in metadata.distributions():
        name=dist.metadata.get("Name","unknown")
        packages.append(f"{name}=={dist.version}")
        target=destination/name
        target.mkdir(exist_ok=True)
        (target/"METADATA.txt").write_text(dist.read_text("METADATA") or f"{name}=={dist.version}\n",encoding="utf-8")
        for file in dist.files or []:
            text=str(file).lower()
            if any(word in text for word in ("license","copying","copyright")):
                source=Path(dist.locate_file(file))
                if source.is_file():
                    # Preserve relative paths without allowing a package path to escape.
                    parts=[p for p in Path(str(file)).parts if p not in ("..",".")]
                    dest=target.joinpath(*parts)
                    dest.parent.mkdir(parents=True,exist_ok=True); shutil.copy2(source,dest)
    python_license=Path(sys.base_prefix)/"LICENSE.txt"
    if python_license.exists(): shutil.copy2(python_license,destination/"PYTHON_LICENSE.txt")
    (destination/"PACKAGES.txt").write_text("\n".join(sorted(packages))+"\n",encoding="utf-8")


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--resume",type=Path,help="Resume packaging an incomplete release with unchanged application source")
    args=parser.parse_args()
    if sys.platform not in ("win32","darwin"):
        raise RuntimeError("Build on Windows or macOS; cross-compilation is not supported")
    mac=sys.platform=="darwin"
    arch=platform.machine().lower()
    label=f"mac_{arch}" if mac else "win_x64"
    results=ROOT/"validation"/"results.json"
    gui=ROOT/"validation"/"gui_test"/"PASS.json"
    if not results.exists() or len(json.loads(results.read_text())["matlab"])!=9:
        raise RuntimeError("Run validate.py --reference validation/reference first")
    if results.stat().st_mtime < max((ROOT/n).stat().st_mtime for n in ("core.py","validate.py")):
        raise RuntimeError("Numerical validation is stale; rerun validate.py")
    if not gui.exists() or gui.stat().st_mtime < max((ROOT/n).stat().st_mtime for n in ("app.py","smoke_test.py","core.py","cutaway.py","wave_palette.py","validate_display.py")):
        raise RuntimeError("GUI validation is stale; run app.py --smoke-test validation/gui_test")
    stamp=datetime.now().strftime("%Y%m%d_%H%M%S")
    release=ROOT/"releases"/f"{VERSION}_{label}_{stamp}"
    def executable_path(folder):
        if mac:
            return folder/"application"/"MREPhantomPython.app"/"Contents"/"MacOS"/"MREPhantomPython"
        return folder/"application"/"MREPhantomPython"/"MREPhantomPython.exe"
    if args.resume:
        release=args.resume.resolve()
        if release.parent!=(ROOT/"releases").resolve() or not (release/"INCOMPLETE.txt").exists():
            raise RuntimeError("Resume requires an incomplete release directly under python_app/releases")
        exe=executable_path(release)
        if not exe.exists() or exe.stat().st_mtime<max((ROOT/n).stat().st_mtime for n in ("core.py","app.py","smoke_test.py")):
            raise RuntimeError("Executable is missing or stale; start a new build")
    else:
        release.mkdir(parents=True)
    (release/"INCOMPLETE.txt").write_text("Do not distribute until build.py finishes successfully.\n")
    command=[sys.executable,"-m","PyInstaller","--noconfirm","--clean","--windowed","--onedir",
        "--name","MREPhantomPython","--distpath",str(release/"application"),
        "--workpath",str(ROOT/"build"/stamp),"--specpath",str(ROOT/"build"),
        "--exclude-module","PySide6.QtWebEngineCore","--exclude-module","PySide6.QtWebEngineWidgets",
        "--exclude-module","PySide6.QtPdf","--exclude-module","tkinter"]
    if mac: command.extend(["--target-arch",arch])
    command.append(str(ROOT/"app.py"))
    print("Building",release,flush=True)
    if not args.resume: run(command,release/"build.log")
    # Keep documentation outside the signed .app to preserve its signature.
    bundle=release/"application" if mac else release/"application"/"MREPhantomPython"
    executable=executable_path(release)
    # Qt uses the Windows ICU API. PyInstaller can mistakenly collect Poppler's
    # incompatible ICU from PATH; let Windows resolve its own system library.
    for name in (() if mac else ("icuuc.dll","icudt78.dll")):
        unwanted=bundle/"_internal"/name
        if unwanted.exists(): unwanted.unlink()
    for name in (("README.md","INSTALL_MAC.txt") if mac else ("README.md","INSTALL_AND_USE.txt","requirements-lock.txt")):
        shutil.copy2(ROOT/name,bundle/name)
    if mac:
        (bundle/"requirements-lock-mac.txt").write_text("\n".join(sorted(
            f"{d.metadata['Name']}=={d.version}" for d in metadata.distributions()))+"\n",encoding="utf-8")
    licenses(bundle/"THIRD_PARTY_LICENSES")
    validation=release/"validation"; validation.mkdir(exist_ok=True)
    shutil.copy2(results,validation/"matlab_comparison.json")
    test=release/"test_outputs"; test.mkdir(exist_ok=True)
    env=os.environ.copy(); env["MPLCONFIGDIR"]=str(ROOT/"validation"/"matplotlib")
    # Remove development Python/MATLAB paths from this child environment.
    env.pop("PYTHONPATH",None); env.pop("PYTHONHOME",None)
    env["PATH"]=os.pathsep.join(p for p in env.get("PATH","").split(os.pathsep)
        if "matlab" not in p.lower() and "python" not in p.lower())
    run([str(executable),"--smoke-test",str(test)],release/"compiled_test.log",env)
    passed=json.loads((test/"PASS.json").read_text())
    if not passed.get("frozen"): raise RuntimeError("Smoke test was not run in the packaged executable")
    shutil.copy2(test/"PASS.json",validation/"compiled_GUI.json")
    for name in ("startup_panel.png","warning_panel.png"):
        shutil.copy2(test/name,release/name)
    errors={}
    with threadpool_limits(limits=2):
        for case in ("container","top_disk"):
            settings=json.loads((test/case/"settings.json").read_text())
            reference=simulate(Config(**settings["config"]))
            with np.load(test/case/"simulation.npz",allow_pickle=False) as actual:
                for key in ("ur","uz","relativez","sr","sz","slowr","slowz"):
                    if key not in actual: continue
                    expected=getattr(reference,key)
                    error=float(np.linalg.norm((actual[key]-expected).ravel())/max(np.linalg.norm(expected.ravel()),1e-30))
                    if error>1e-10: raise AssertionError((case,key,error))
                    errors[f"{case}.{key}"]=error
    (validation/"compiled_source_comparison.json").write_text(json.dumps(errors,indent=2))
    hashes={p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in ROOT.glob("*.py")}
    (release/"SOURCE_SHA256.json").write_text(json.dumps(hashes,indent=2))
    info=dict(version=VERSION,matlabReference="0.3.6",python=sys.version,platform=platform.platform(),
              built=datetime.now().isoformat(),runtimeRequired="None; bundled Python and libraries",signed=False,
              separateCleanMachineTest=False,architecture=arch,
              signing="ad-hoc, not notarized" if mac else "unsigned")
    (bundle/"BUILD_INFO.json").write_text(json.dumps(info,indent=2))
    if mac:
        app=bundle/"MREPhantomPython.app"
        run(["/usr/bin/codesign","--verify","--deep","--strict",str(app)],release/"signature_check.log")
        archive=release/f"MREPhantomPython_{VERSION}_{label}.zip"
        # ditto preserves executable permissions and the symlinks in a Qt .app.
        # Include only the .app plus documentation; PyInstaller's intermediate
        # onedir output is not distributed a second time.
        staging=release/"mac_package"; staging.mkdir()
        for item in bundle.iterdir():
            if item.name=="MREPhantomPython": continue
            target=staging/item.name
            if item.is_dir(): shutil.copytree(item,target,symlinks=True)
            else: shutil.copy2(item,target)
        run(["/usr/bin/ditto","-c","-k","--sequesterRsrc",str(staging),str(archive)],release/"archive.log")
    else:
        archive=Path(shutil.make_archive(str(release/f"MREPhantomPython_{VERSION}_{label}"),"zip",release/"application"))
    (release/"SHA256SUMS.txt").write_text(hashlib.sha256(archive.read_bytes()).hexdigest()+"  "+archive.name+"\n"+
        hashlib.sha256(executable.read_bytes()).hexdigest()+"  "+executable.relative_to(release).as_posix()+"\n")
    # Only generated test exports in this newly created release are removed.
    if test.resolve().parent!=release.resolve(): raise RuntimeError("Unexpected test directory")
    try:
        shutil.rmtree(test)
    except PermissionError:
        # OneDrive may retain a directory handle after its contents are removed.
        # Test exports live outside application/ and are never in the ZIP.
        print("Optional test-output cleanup deferred:",test,flush=True)
    (release/"INCOMPLETE.txt").unlink()
    (release/"COMPLETE.txt").write_text("Source numerical/GUI and actual frozen execution checks passed.\n")
    print("READY",archive,flush=True)


if __name__=="__main__": main()
