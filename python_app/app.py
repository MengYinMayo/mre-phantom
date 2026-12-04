"""Qt desktop interface for the independently packaged Python MRE Phantom."""
import os
import sys
import traceback
from pathlib import Path
from datetime import datetime
import numpy as np
from PySide6 import QtCore, QtWidgets, QtGui
import matplotlib
from matplotlib.figure import Figure
from matplotlib.backends.backend_qtagg import FigureCanvasQTAgg
from matplotlib.colors import LinearSegmentedColormap
from threadpoolctl import threadpool_limits
from core import (Config, CONTAINER, TOP, VERSION, simulate, components, snapshot,
                  recording, save_simulation, properties)
from cutaway import draw as draw_cutaway, palette


class Solver(QtCore.QThread):
    result = QtCore.Signal(object)
    failed = QtCore.Signal(str)
    progress = QtCore.Signal(int,int)

    def __init__(self, config):
        super().__init__(); self.config=config

    def run(self):
        try:
            with threadpool_limits(limits=2):
                result=[simulate(c,lambda a,b:self.progress.emit(a,b)) for c in self.config]
            self.result.emit(result)
        except Exception:
            self.failed.emit(traceback.format_exc())


class Window(QtWidgets.QMainWindow):
    def __init__(self, auto_start=True):
        super().__init__()
        self.setWindowTitle(f"MRE Phantom Python {VERSION} | two-material comparison")
        self.resize(1500,1000)
        self.s=None; self.simulations=[]; self.worker=None; self.dirty=True; self.busy=False; self.frame_time=0
        self.fields={}; self.labels={}; self.physical=[]
        root=QtWidgets.QWidget(); self.setCentralWidget(root)
        layout=QtWidgets.QHBoxLayout(root)
        scroll=QtWidgets.QScrollArea(); scroll.setWidgetResizable(True); scroll.setMinimumWidth(420); scroll.setMaximumWidth(470)
        panel=QtWidgets.QWidget(); form=QtWidgets.QFormLayout(panel)
        form.setFieldGrowthPolicy(QtWidgets.QFormLayout.FieldGrowthPolicy.AllNonFixedFieldsGrow)
        scroll.setWidget(panel); layout.addWidget(scroll)
        self.form=form
        title=QtWidgets.QLabel("Homogeneous cylindrical phantom"); title.setStyleSheet("font-weight:bold;font-size:15px")
        form.addRow(title)
        c=Config()
        self.choice("sourceMode","Vibration method",[CONTAINER,TOP],c.sourceMode)
        specs=[("f0","Frequency (Hz)",c.f0,10,200,1),
               ("Gp","Storage G' (kPa)",c.Gp/1000,.1,100,.1),
               ("Gpp","Loss G'' (kPa)",c.Gpp/1000,.001,100,.01),
               ("rho","Density (kg/m³)",c.rho,500,2000,10),
               ("diameter","Phantom diameter (mm)",c.radius*2000,20,600,5),
               ("height","Phantom height (mm)",c.height*1000,10,400,5),
               ("sourceDiameter","Pressure disk diameter (mm)",c.sourceRadius*2000,5,300,5),
               ("pressure","Center pressure (Pa)",c.pressure,.001,10000,1),
               ("containerAmplitude","Container peak motion (µm)",c.containerAmplitude*1e6,.001,1000,1)]
        for key,label,value,low,high,step in specs: self.number(key,label,value,low,high,step)
        self.choice("containerTop","Top boundary",["Bonded lid","Free surface"],c.containerTop)
        self.choice("model","Material model",["Kelvin-Voigt","Springpot"],c.model)
        self.choice("excitation","Excitation",["Harmonic","Short multitone burst"],c.excitation)
        self.number("burstCycles","Burst length (cycles)",4,1,12,1)
        self.choice("component","Field / frame",["Container: relative","Container: laboratory"],"Container: relative",False)
        self.choice("topColor","Wavefield color",["Axial u_z","Radial u_r"],"Axial u_z",False)
        self.choice("palette","Zero-motion color",["Black (awave)","White (blue-white-red)"],"Black (awave)",False)
        self.number("azimuth","View azimuth (deg)",-45,-180,180,5,False)
        self.number("elevation","View elevation (deg)",25,-85,85,5,False)
        self.number("depth","Cut depth from top (mm)",100,0,400,1,False)
        self.number("colorLimit","Color limit (µm; 0 auto)",0,0,100000,.1,False)
        self.number("arrowGain","Vector gain (0 hides)",1,0,20,.1,False)
        self.time=QtWidgets.QSlider(QtCore.Qt.Orientation.Horizontal); self.time.setRange(0,1000)
        self.time.valueChanged.connect(self.time_changed); form.addRow("Phase / record position",self.time)
        buttons=QtWidgets.QWidget(); bl=QtWidgets.QHBoxLayout(buttons); bl.setContentsMargins(0,0,0,0)
        self.update_button=QtWidgets.QPushButton("Update fields"); self.update_button.clicked.connect(self.compute)
        self.play_button=QtWidgets.QPushButton("Play"); self.play_button.clicked.connect(self.play)
        self.save_button=QtWidgets.QPushButton("Save"); self.save_button.clicked.connect(self.save_dialog)
        for b in (self.update_button,self.play_button,self.save_button): bl.addWidget(b)
        form.addRow(buttons)
        self.metrics=QtWidgets.QLabel(); self.metrics.setWordWrap(True); self.metrics.setTextInteractionFlags(QtCore.Qt.TextInteractionFlag.TextSelectableByMouse)
        self.metrics.setStyleSheet("background:#f4f6f8;padding:7px;")
        self.metrics.hide()
        self.status=QtWidgets.QLabel("Initializing"); self.status.setWordWrap(True); form.addRow(self.status)
        self.warning=QtWidgets.QLabel(); self.warning.setWordWrap(True); self.warning.setMinimumHeight(110); self.warning.hide()
        right=QtWidgets.QWidget(); rl=QtWidgets.QVBoxLayout(right); layout.addWidget(right,1)
        materials=QtWidgets.QHBoxLayout(); rl.addLayout(materials)
        self.material_metrics=[]; self.material_warnings=[]
        for index in range(2):
            group=QtWidgets.QGroupBox(f"Phantom {'AB'[index]}"); box=QtWidgets.QVBoxLayout(group)
            edits=QtWidgets.QHBoxLayout(); box.addLayout(edits)
            for base,label,value in (("Gp","Storage G′ (kPa)",2 if index==0 else 5),("Gpp","Loss G″ (kPa)",.2 if index==0 else 1)):
                key=base if index==0 else base+"B"
                if index==0:
                    field=self.fields[key]; self.form.takeRow(field); self.labels[key].hide()
                else:
                    field=QtWidgets.QDoubleSpinBox(); field.setDecimals(3); field.setRange(.1 if base=="Gp" else .001,100)
                    field.setSingleStep(.1 if base=="Gp" else .01); field.setValue(value)
                    self.fields[key]=field; self.physical.append(field); field.valueChanged.connect(self.changed)
                field.setMinimumWidth(70); edits.addWidget(QtWidgets.QLabel(label)); edits.addWidget(field)
            metrics=QtWidgets.QLabel(); metrics.setWordWrap(True); box.addWidget(metrics)
            self.material_metrics.append(metrics); materials.addWidget(group,1)
        self.metrics=self.material_metrics[0]
        self.fig=Figure(figsize=(10,8),layout="constrained")
        self.canvas=FigureCanvasQTAgg(self.fig); rl.addWidget(self.canvas,1)
        warnings=QtWidgets.QHBoxLayout(); rl.addLayout(warnings)
        for index in range(2):
            label=QtWidgets.QLabel(); label.setWordWrap(True); label.setMinimumHeight(65)
            warnings.addWidget(label,1); self.material_warnings.append(label)
        self.warning=self.material_warnings[0]
        capture=QtWidgets.QHBoxLayout(); rl.addLayout(capture)
        capture.addWidget(QtWidgets.QLabel("Recording rate (fps)"))
        self.fps=QtWidgets.QDoubleSpinBox(); self.fps.setRange(1,240); self.fps.setValue(240); self.fps.setDecimals(0)
        capture.addWidget(self.fps)
        self.sampling=QtWidgets.QComboBox(); self.sampling.addItems(["MRE phase steps","Camera samples"]); capture.addWidget(self.sampling)
        self.note=QtWidgets.QLabel(); self.note.setWordWrap(True); rl.addWidget(self.note)
        self.fps.valueChanged.connect(self.display_changed); self.sampling.currentTextChanged.connect(self.display_changed)
        self.timer=QtCore.QTimer(self); self.timer.setInterval(80); self.timer.timeout.connect(self.tick)
        self.cmap=LinearSegmentedColormap.from_list("mre",[(.15,.3,.8),(1,1,1),(.8,.15,.15)])
        self.fields["sourceMode"].currentTextChanged.connect(self.method_changed)
        self.method_changed()
        if auto_start: QtCore.QTimer.singleShot(0,self.compute)

    def number(self,key,label,value,low,high,step,physical=True):
        field=QtWidgets.QDoubleSpinBox(); field.setRange(low,high); field.setDecimals(3); field.setSingleStep(step); field.setValue(value)
        self.add_field(key,label,field,physical)
        field.valueChanged.connect(self.changed if physical else self.display_changed)

    def choice(self,key,label,items,value,physical=True):
        field=QtWidgets.QComboBox(); field.addItems(items); field.setCurrentText(value)
        self.add_field(key,label,field,physical)
        field.currentTextChanged.connect(self.changed if physical else self.display_changed)

    def add_field(self,key,label,field,physical):
        lab=QtWidgets.QLabel(label); lab.setWordWrap(True); lab.setFixedWidth(205)
        field.setMinimumWidth(170); self.form.addRow(lab,field)
        self.fields[key]=field; self.labels[key]=lab
        if physical: self.physical.append(field)

    def value(self,key):
        w=self.fields[key]
        return w.currentText() if isinstance(w,QtWidgets.QComboBox) else w.value()

    def config(self,index=0):
        c=Config()
        for key in ("f0","rho","pressure","burstCycles","sourceMode","containerTop","model","excitation"):
            setattr(c,key,self.value(key))
        suffix="B" if index else ""
        c.Gp=self.value("Gp"+suffix)*1000; c.Gpp=self.value("Gpp"+suffix)*1000
        c.radius=self.value("diameter")/2000; c.height=self.value("height")/1000
        c.sourceRadius=self.value("sourceDiameter")/2000; c.containerAmplitude=self.value("containerAmplitude")/1e6
        return c

    def method_changed(self,*_):
        container=self.value("sourceMode")==CONTAINER
        for key in ("sourceDiameter","pressure"):
            self.form.setRowVisible(self.fields[key],not container)
        for key in ("containerAmplitude","containerTop"):
            self.form.setRowVisible(self.fields[key],container)
        box=self.fields["component"]
        box.blockSignals(True); box.clear()
        box.addItems(["Container: relative","Container: laboratory"] if container else ["Slow: surface + shear","Shear (SV)"])
        box.setCurrentText("Container: relative" if container else "Shear (SV)")
        box.blockSignals(False)
        self.fields["elevation"].setValue(25)
        self.changed()

    def changed(self,*_):
        if self.busy: return
        self.dirty=True
        if hasattr(self,"timer"): self.timer.stop()
        if hasattr(self,"status"):
            self.play_button.setText("Play"); self.play_button.setEnabled(False); self.save_button.setEnabled(False)
            self.status.setText("Parameters changed. Click Update fields; maps still show the previous calculation.")
            self.warning.setText("Assessment pending: update fields after changing parameters.")
            self.warning.setStyleSheet("background:#f1f1f1;padding:8px;")
            self.update_material_metrics()
            for label in self.material_warnings[1:]:
                label.setText(self.warning.text()); label.setStyleSheet(self.warning.styleSheet())

    def set_busy(self,busy):
        self.busy=busy
        for w in self.physical: w.setEnabled(not busy)
        self.update_button.setEnabled(not busy)
        self.play_button.setEnabled(not busy and not self.dirty)
        self.save_button.setEnabled(not busy and not self.dirty)

    def compute(self):
        if self.busy: return
        self.timer.stop(); self.play_button.setText("Play"); self.set_busy(True)
        try:
            configs=[self.config(i) for i in range(2)]
            for c in configs: c.validate()
            self.worker=Solver(configs)
            self.worker.progress.connect(lambda a,b:self.status.setText(f"Computing frequency {a}/{b}…"))
            self.worker.result.connect(self.accept_result); self.worker.failed.connect(self.fail)
            self.worker.start()
        except Exception: self.fail(traceback.format_exc())

    def fail(self,message):
        self.dirty=True; self.set_busy(False)
        self.status.setText("Calculation failed. "+message.splitlines()[-1])
        self.warning.setText("Assessment unavailable: calculation failed.")
        self.warning.setStyleSheet("background:#f1f1f1;padding:8px;")
        for label in self.material_warnings[1:]:
            label.setText(self.warning.text()); label.setStyleSheet(self.warning.styleSheet())
        self.last_error=message

    def accept_result(self,result):
        self.simulations=result; s=result[0]; self.s=s; self.dirty=False; self.frame_time=0
        self.time.blockSignals(True); self.time.setValue(0); self.time.blockSignals(False)
        self.fields["depth"].blockSignals(True)
        self.fields["depth"].setMaximum(s.config.height*1000)
        self.fields["depth"].blockSignals(False)
        self.set_busy(False); self.assessment(); self.render()
        self.status.setText(f"Ready | {len(s.frequency)} frequencies | {s.config.excitation}")

    def update_material_metrics(self):
        if not hasattr(self,"material_metrics"): return
        for index,label in enumerate(self.material_metrics):
            c=self.config(index); p=properties(c)
            label.setText(f"Equivalent harmonic damping ratio: {p.dampingRatio:.3f} ({100*p.dampingRatio:.1f}%) at {c.f0:g} Hz\n"
                          f"Shear speed {p.speed:.3f} m/s | λ {p.wavelength*1000:.1f} mm | Attenuation {p.alpha:.3f} Np/m\n"
                          f"Loss tangent {p.lossTangent:.3f} | Loss angle {p.lossAngle:.2f}° | Viscosity {p.viscosity:.3f} Pa·s")
            label.setToolTip("Equivalent harmonic damping ratio = G″/(2G′) at the central frequency; not a measured modal ring-down ratio.")

    def assessment(self):
        self.update_material_metrics()
        for s,label in zip(self.simulations,self.material_warnings):
            d=s.interference
            if d["warning"]: text="WARNING: substantial standing-like pattern detected (heuristic)."
            elif d["assessed"]: text="No strong standing signature detected; interference may still occur."
            else: text="Standing-wave assessment inconclusive; interference is not excluded."
            text+=("\nTry increasing loss modulus or adjusting diameter/height; higher loss changes wavelength."
                   if s.config.sourceMode==CONTAINER else "\nTry higher loss or a different disk diameter. Matched exterior: no wall echoes.")
            label.setText(text); label.setStyleSheet("padding:6px;background:"+("#ffe6bd;" if d["warning"] else "#f1f1f1;"))

    def display_changed(self,*_):
        if self.s is not None and not self.dirty and not self.busy: self.render()

    def time_changed(self,value):
        if self.s is None or self.dirty or self.busy: return
        q=recording(self.s,self.fps.value(),self.sampling.currentText(),0)
        self.frame_time=value/1000*q.duration; self.render()

    def play(self):
        if self.dirty or self.busy: return
        if self.timer.isActive(): self.timer.stop(); self.play_button.setText("Play")
        else: self.timer.start(); self.play_button.setText("Pause")

    def tick(self):
        if self.s is None or self.dirty or self.busy: return
        s=self.s; q=recording(s,self.fps.value(),self.sampling.currentText(),self.frame_time)
        step=1/self.fps.value() if q.camera else s.duration/(48 if s.config.excitation=="Harmonic" else 160)
        self.frame_time=(q.time+step) if q.time+step<=q.duration else 0
        self.time.blockSignals(True); self.time.setValue(int(1000*self.frame_time/q.duration)); self.time.blockSignals(False)
        self.render()

    def render(self):
        if self.s is None or self.dirty: return
        s=self.s; c=s.config
        q=recording(s,self.fps.value(),self.sampling.currentText(),self.frame_time); self.frame_time=q.time
        component=self.value("component"); axial=self.value("topColor")=="Axial u_z"
        black=self.value("palette")=="Black (awave)"; cmap=palette(black)
        fg="white" if black else "black"; bg="black" if black else "white"
        limit=self.value("colorLimit"); auto=limit==0; limit=max(limit,.001); peak=0
        for sim in self.simulations:
            ar,az=components(sim,component); weights=abs(sim.coefficient)
            peak=max(peak,float(np.max(np.hypot(abs(ar),abs(az))@weights)))
            if auto: limit=max(limit,float(np.max(abs(az if axial else ar)@weights))*1e6)
        scale=self.value("arrowGain")*min(c.radius,c.height)*1000/8/max(peak,np.finfo(float).eps)
        self.fig.clear(); self.fig.set_facecolor(bg)
        grid=self.fig.add_gridspec(2,2,height_ratios=[4,1]); self.comparison_axes=[]
        container=c.sourceMode==CONTAINER
        for index,sim in enumerate(self.simulations):
            ax=self.fig.add_subplot(grid[0,index],projection="3d"); self.comparison_axes.append(ax)
            v=snapshot(sim,q.time,self.value("depth")/1000,component)
            draw_cutaway(ax,sim,v,axial,limit,self.value("azimuth"),self.value("elevation"),cmap,scale,black)
            crop="Cut to bottom" if container else "Top to cut"
            ax.set_title(f"{crop}: {v.depth*1000:.1f} mm | t={q.time*1000:.1f} ms\n{self.value('topColor')} | {component}",color=fg,fontsize=9)
        drive=self.fig.add_subplot(grid[1,0]); att=self.fig.add_subplot(grid[1,1])
        drive.plot(s.driveTime*1000,s.drive*(c.containerAmplitude*1e6 if container else c.pressure),color="tab:cyan" if black else "tab:blue")
        drive.set(xlabel="Time (ms)",ylabel="µm" if container else "Pa",title="Container motion" if container else "Center normal pressure")
        dist=np.linspace(0,max(c.height,c.radius),200)
        for sim,name in zip(self.simulations,("A","B")): att.plot(dist*1000,np.exp(-sim.properties.alpha*dist),label=name)
        att.legend(fontsize=7); att.set(xlabel="Propagation distance (mm)",ylabel="Relative amplitude",title="Intrinsic plane shear decay at f₀")
        for ax in (drive,att):
            ax.set_facecolor(bg); ax.tick_params(colors=fg,labelsize=7); ax.grid(True,alpha=.2)
            for text in (ax.title,ax.xaxis.label,ax.yaxis.label): text.set_color(fg); text.set_fontsize(8)
            for spine in ax.spines.values(): spine.set_color(fg)
        self.canvas.draw_idle()
        sampling=("MRE phase steps: synchronized simulation times; not an MR acquisition model."
                  if not q.camera else f"{'CAMERA ALIASING RISK' if q.aliasRisk else 'Below camera Nyquist limit'}: {q.fps:g} fps, Nyquist {q.nyquist:g} Hz; highest modeled {q.maxFrequency:g} Hz.")
        outlines="Solid: cut / below; dotted: geometry above cut." if container else "Solid: top / cut; dotted: geometry below cut."
        self.note.setText(sampling+"\n"+outlines+" Vectors magnified: horizontal in-plane; vertical radial/axial.\n"+
            ("Relative view subtracts rigid translation; it does not isolate shear waves. Input is actual container motion, not gun stroke." if container else "Top pressure disk: matched exterior, no side/bottom wall echoes. Full geometry remains simulated at every cut depth."))

    def export(self,folder):
        if self.s is None or self.dirty or self.busy: raise ValueError("Update fields before saving")
        folder=Path(folder); folder.mkdir(parents=True,exist_ok=True)
        view=dict(time=self.frame_time,depth_mm=self.value("depth"),component=self.value("component"),
                  topColor=self.value("topColor"),palette=self.value("palette"),vectorGain=self.value("arrowGain"),
                  azimuth=self.value("azimuth"),elevation=self.value("elevation"),colorLimit_um=self.value("colorLimit"),
                  vectorProjection="Horizontal: in-plane; vertical: radial/axial",fps=self.fps.value(),sampling=self.sampling.currentText())
        save_simulation(self.s,folder,view)  # legacy A export
        for sim,name in zip(self.simulations,("phantom_A","phantom_B")):
            save_simulation(sim,folder/name,view)
        self.canvas.draw(); QtWidgets.QApplication.processEvents()
        self.fig.savefig(folder/"wave_fields.png",dpi=160)
        if not self.grab().save(str(folder/"control_panel.png")): raise OSError("Could not save panel image")
        self.status.setText(f"Saved data and images: {folder}")

    def save_dialog(self):
        folder=QtWidgets.QFileDialog.getExistingDirectory(self,"Choose output folder")
        if not folder: return
        try: self.export(Path(folder)/datetime.now().strftime("mre_%Y%m%d_%H%M%S_%f"))
        except Exception as exc: QtWidgets.QMessageBox.critical(self,"Save failed",str(exc))

    def closeEvent(self,event):
        if self.worker is not None and self.worker.isRunning():
            self.status.setText("Calculation is still finishing; close after it completes."); event.ignore(); return
        self.timer.stop(); event.accept()


def main():
    if "--smoke-test" in sys.argv:
        os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
    application=QtWidgets.QApplication(sys.argv)
    # A packaged font also makes headless test screenshots readable on Windows.
    font=Path(matplotlib.get_data_path())/"fonts"/"ttf"/"DejaVuSans.ttf"
    font_id=QtGui.QFontDatabase.addApplicationFont(str(font))
    families=QtGui.QFontDatabase.applicationFontFamilies(font_id)
    if families: application.setFont(QtGui.QFont(families[0],9))
    application.setApplicationName("MRE Phantom Python")
    if "--smoke-test" in sys.argv:
        from smoke_test import run
        folder=Path(sys.argv[sys.argv.index("--smoke-test")+1])
        folder.mkdir(parents=True,exist_ok=True)
        try:
            run(application,folder)
            return 0
        except Exception:
            (folder/"FAIL.txt").write_text(traceback.format_exc(),encoding="utf-8")
            return 1
    window=Window(); window.show()
    return application.exec()


if __name__ == "__main__":
    sys.exit(main())
