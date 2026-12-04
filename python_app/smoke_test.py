"""Same UI exercise is callable from Python and the packaged executable."""
import sys
import time
import json
from dataclasses import replace
from pathlib import Path
from PySide6 import QtCore
import numpy as np
from app import Window
from core import CONTAINER, TOP, VERSION


def run(application,folder):
    folder=Path(folder); window=Window(auto_start=False); window.show(); application.processEvents()
    def wait():
        deadline=time.monotonic()+600
        while window.busy or (window.worker and window.worker.isRunning()):
            application.processEvents(); time.sleep(.02)
            if time.monotonic()>deadline: raise TimeoutError("GUI calculation timed out")
        application.processEvents()
        if window.dirty: raise AssertionError(getattr(window,"last_error","Calculation did not finish"))
    def update(): window.compute(); wait()
    try:
        from validate_display import run as display_checks
        assert display_checks()
        assert window.sampling.currentText()=="MRE phase steps"
        assert window.value("depth")==100 and window.value("sourceDiameter")==100
        assert "0.050 (5.0%)" in window.material_metrics[0].text()
        assert "0.100 (10.0%)" in window.material_metrics[1].text()
        window.fields["Gpp"].setValue(.4)
        assert "0.100 (10.0%)" in window.material_metrics[0].text()
        window.fields["Gpp"].setValue(.2)
        update()
        assert len(window.simulations)==2 and window.simulations[1].config.Gp==5000
        assert window.simulations[1].config.Gpp==1000
        limits=[ax._mre_limit for ax in window.comparison_axes]
        scales=[ax._mre_scale for ax in window.comparison_axes]
        assert limits[0]==limits[1] and scales[0]==scales[1]
        window.fields["depth"].setValue(37.3)
        assert [ax._mre_limit for ax in window.comparison_axes]==limits
        assert [ax._mre_scale for ax in window.comparison_axes]==scales
        window.fields["arrowGain"].setValue(0)
        assert window.comparison_axes[0]._mre_scale==0
        window.fields["arrowGain"].setValue(1)
        window.fields["palette"].setCurrentText("White (blue-white-red)")
        assert window.comparison_axes[0].get_facecolor()==(1,1,1,1)
        window.fields["palette"].setCurrentText("Black (awave)")
        assert window.comparison_axes[0].get_facecolor()==(0,0,0,1)
        window.fields["depth"].setValue(100)
        assert window.s.config.sourceMode==CONTAINER and window.s.config.containerTop=="Bonded lid"
        assert window.s.config.Gpp==200 and np.max(abs(window.s.relativez[0]))==0
        window.canvas.draw(); window.grab().save(str(folder/"startup_panel.png"))
        window.fields["Gpp"].setValue(.001); assert "pending" in window.warning.text()
        update(); assert window.s.interference["warning"]
        window.canvas.draw(); window.grab().save(str(folder/"warning_panel.png"))
        window.fields["Gpp"].setValue(.2)
        window.fields["diameter"].setValue(80); window.fields["height"].setValue(60)
        window.fields["sourceDiameter"].setValue(300)  # Inactive disk input must be ignored.
        update()
        window.fields["component"].setCurrentText("Container: laboratory")
        window.fields["component"].setCurrentText("Container: relative")
        window.fields["depth"].setValue(25); window.time.setValue(200)
        window.play(); application.processEvents(); window.tick(); window.play()
        window.export(folder/"container")
        assert (folder/"container"/"phantom_B"/"simulation.npz").exists()
        check=np.load(folder/"container"/"simulation.npz",allow_pickle=False)
        np.testing.assert_array_equal(check["uz"],window.s.uz); check.close()
        window.fields["containerTop"].setCurrentText("Free surface")
        window.fields["model"].setCurrentText("Springpot")
        window.fields["excitation"].setCurrentText("Short multitone burst"); update()
        assert len(window.s.frequency)==80
        window.fields["sourceMode"].setCurrentText(TOP)
        assert window.value("component")=="Shear (SV)" and window.value("elevation")==25
        window.fields["sourceDiameter"].setValue(24)
        window.fields["excitation"].setCurrentText("Harmonic"); update()
        assert "no wall echoes" in window.warning.text()
        window.fields["component"].setCurrentText("Shear (SV)"); window.render()
        window.fields["excitation"].setCurrentText("Short multitone burst"); update()
        window.time.setValue(250); window.export(folder/"top_disk")
        assert len(window.s.frequency)==80 and window.s.config.Gpp==200
        window.fields["sourceMode"].setCurrentText(CONTAINER)
        window.fields["excitation"].setCurrentText("Harmonic"); update()
        report=dict(version=VERSION,frozen=bool(getattr(sys,"frozen",False)),passed=True,
                    checks=["startup","bonded lid","low-loss warning","pending status","both methods",
                            "both materials","harmonic/burst","frame/depth/time","playback","save/reload","switch back"])
        (folder/"PASS.json").write_text(json.dumps(report,indent=2),encoding="utf-8")
    finally:
        if window.worker and window.worker.isRunning(): window.worker.wait()
        window.timer.stop(); window.close(); application.processEvents()
