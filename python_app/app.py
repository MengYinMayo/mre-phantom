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
                  recording, save_simulation)


class Solver(QtCore.QThread):
    result = QtCore.Signal(object)
    failed = QtCore.Signal(str)
    progress = QtCore.Signal(int,int)

    def __init__(self, config):
        super().__init__(); self.config=config

    def run(self):
        try:
            with threadpool_limits(limits=2):
                result=simulate(self.config,lambda a,b:self.progress.emit(a,b))
            self.result.emit(result)
        except Exception:
            self.failed.emit(traceback.format_exc())


class Window(QtWidgets.QMainWindow):
    def __init__(self, auto_start=True):
        super().__init__()
        self.setWindowTitle(f"MRE Phantom Python {VERSION} | MATLAB 0.2.4 numerical port")
        self.resize(1500,1000)
        self.s=None; self.worker=None; self.dirty=True; self.busy=False; self.frame_time=0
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
        self.choice("topColor","Top-view color",["Axial u_z","Radial u_r"],"Axial u_z",False)
        self.choice("sideColor","Side-view color",["Axial u_z","Horizontal u_x"],"Axial u_z",False)
        self.number("depth","Slice depth (mm)",30,0,400,1,False)
        self.number("colorLimit","Color limit (µm; 0 auto)",0,0,100000,.1,False)
        self.number("arrowGain","Arrow display gain",1,.1,20,.1,False)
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
        form.addRow(self.metrics)
        self.status=QtWidgets.QLabel("Initializing"); self.status.setWordWrap(True); form.addRow(self.status)
        self.warning=QtWidgets.QLabel(); self.warning.setWordWrap(True); self.warning.setMinimumHeight(110); form.addRow(self.warning)
        right=QtWidgets.QWidget(); rl=QtWidgets.QVBoxLayout(right); layout.addWidget(right,1)
        self.fig=Figure(figsize=(10,8),layout="constrained")
        self.canvas=FigureCanvasQTAgg(self.fig); rl.addWidget(self.canvas,1)
        capture=QtWidgets.QHBoxLayout(); rl.addLayout(capture)
        capture.addWidget(QtWidgets.QLabel("Recording rate (fps)"))
        self.fps=QtWidgets.QDoubleSpinBox(); self.fps.setRange(1,240); self.fps.setValue(240); self.fps.setDecimals(0)
        capture.addWidget(self.fps)
        self.sampling=QtWidgets.QComboBox(); self.sampling.addItems(["Camera samples","MRE phase steps"]); capture.addWidget(self.sampling)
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

    def config(self):
        c=Config()
        for key in ("f0","rho","pressure","burstCycles","sourceMode","containerTop","model","excitation"):
            setattr(c,key,self.value(key))
        c.Gp=self.value("Gp")*1000; c.Gpp=self.value("Gpp")*1000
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
        box.blockSignals(False)
        self.fields["sideColor"].setCurrentText("Axial u_z" if container else "Horizontal u_x")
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
            c=self.config(); c.validate()
            self.worker=Solver(c)
            self.worker.progress.connect(lambda a,b:self.status.setText(f"Computing frequency {a}/{b}…"))
            self.worker.result.connect(self.accept_result); self.worker.failed.connect(self.fail)
            self.worker.start()
        except Exception: self.fail(traceback.format_exc())

    def fail(self,message):
        self.dirty=True; self.set_busy(False)
        self.status.setText("Calculation failed. "+message.splitlines()[-1])
        self.warning.setText("Assessment unavailable: calculation failed.")
        self.warning.setStyleSheet("background:#f1f1f1;padding:8px;")
        self.last_error=message

    def accept_result(self,s):
        self.s=s; self.dirty=False; self.frame_time=0
        self.time.blockSignals(True); self.time.setValue(0); self.time.blockSignals(False)
        self.fields["depth"].blockSignals(True)
        self.fields["depth"].setMaximum(s.config.height*1000)
        self.fields["depth"].blockSignals(False)
        self.set_busy(False); self.assessment(); self.render()
        self.status.setText(f"Ready | {len(s.frequency)} frequencies | {s.config.excitation}")

    def assessment(self):
        s=self.s; c=s.config; p=s.properties
        self.metrics.setText(f"At {c.f0:g} Hz\nShear speed: {p.speed:.3f} m/s\nMaterial shear λ: {p.wavelength*1000:.1f} mm\n"
            f"Attenuation: {p.alpha:.3f} Np/m ({p.alpha*20/np.log(10)/100:.3f} dB/cm)\n"
            f"1/e distance: {p.decayLength*1000:.1f} mm | Loss tangent: {p.lossTangent:.3f}\n"
            f"Equivalent damping: {p.dampingRatio:.3f} ({100*p.dampingRatio:.1f}%)\n"
            f"Loss angle: {p.lossAngle:.2f}° | Equivalent viscosity: {p.viscosity:.3f} Pa·s\n"+
            (f"Bonded side/bottom | Top: {c.containerTop}\nNominal radial-path attenuation: {100*np.exp(-2*p.alpha*c.radius):.2f}% (not an echo fraction)"
             if c.sourceMode==CONTAINER else f"Matched exterior: no wall echoes\nPlane shear-return estimate: {100*p.roundTrip:.2f}% (not a reflected-field solution)"))
        d=s.interference
        if d["warning"]: text="WARNING: substantial standing-like pattern detected (heuristic)."
        elif d["assessed"]: text="No strong standing-wave signature found by this heuristic; interference may remain."
        else: text="Assessment inconclusive: insufficient spatial cycles or motion. This does not exclude interference."
        if c.sourceMode==CONTAINER:
            text+="\nTry increasing loss modulus or changing diameter/height, then Update fields. Higher loss changes wavelength; geometry shifts resonances. Improvement is not guaranteed."
        else:
            text+="\nTry higher loss modulus or a different pressure-disk diameter, then Update fields. This model has no wall echoes; phantom dimensions change only the sampled region."
        self.warning.setText(text)
        self.warning.setStyleSheet("padding:8px;background:"+("#ffe6bd;" if d["warning"] else "#f1f1f1;"))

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
        component=self.value("component"); v=snapshot(s,q.time,self.value("depth")/1000,component)
        ar,az=components(s,component); weights=abs(s.coefficient)
        bound_r=abs(ar)@weights; bound_z=abs(az)@weights
        side_axial=self.value("sideColor")=="Axial u_z"; top_axial=self.value("topColor")=="Axial u_z"
        side_data=v.sideAxial if side_axial else v.sideHorizontal
        sb=bound_z if side_axial else bound_r
        tb=bound_z if top_axial else bound_r
        auto=self.value("colorLimit")==0
        side_limit=max(np.max(sb)*1e6,.001) if auto else self.value("colorLimit")
        from scipy.interpolate import interp1d
        top_limit=max(np.max(interp1d(s.z,tb,axis=0)(v.depth))*1e6,.001) if auto else self.value("colorLimit")
        self.fig.clear(); grid=self.fig.add_gridspec(2,2,height_ratios=[3,1])
        side=self.fig.add_subplot(grid[0,0]); top=self.fig.add_subplot(grid[0,1]); drive=self.fig.add_subplot(grid[1,0]); att=self.fig.add_subplot(grid[1,1])
        im=side.imshow(side_data*1e6,extent=[-c.radius*1000,c.radius*1000,c.height*1000,0],aspect="equal",cmap=self.cmap,vmin=-side_limit,vmax=side_limit)
        self.fig.colorbar(im,ax=side,shrink=.8,label="µm")
        side.axhline(v.depth*1000,color="seagreen",ls="--",lw=1)
        container=c.sourceMode==CONTAINER
        if container:
            side.plot(np.array([-1,-1,1,1])*c.radius*1000,[0,c.height*1000,c.height*1000,0],color="black",lw=3)
            if c.containerTop=="Bonded lid": side.plot([-c.radius*1000,c.radius*1000],[0,0],color="black",lw=3)
        else: side.plot([-c.sourceRadius*1000,c.sourceRadius*1000],[0,0],color="black",lw=4)
        side.set(xlabel="Diameter coordinate (mm)",ylabel="Depth (mm)",title=f"{component}\n{self.value('sideColor')} (µm), t={q.time*1000:.1f} ms")
        # Arrows preserve radial parity and use the same documented visual gain.
        peak=max(np.max((abs(ar)+abs(az))@weights),np.finfo(float).eps)
        arrow=self.value("arrowGain")*min(c.radius,c.height)*1000/12/peak
        zi=np.unique(np.linspace(0,len(s.z)-1,15).astype(int)); xi=np.unique(np.linspace(0,len(v.sideX)-1,21).astype(int))
        side.quiver(v.sideX[xi]*1000,s.z[zi]*1000,v.sideHorizontal[np.ix_(zi,xi)]*arrow,v.sideAxial[np.ix_(zi,xi)]*arrow,angles="xy",scale_units="xy",scale=1,width=.003)
        axis=np.linspace(-c.radius,c.radius,151); x,y=np.meshgrid(axis,axis); radius=np.hypot(x,y)
        profile=v.topAxial if top_axial else v.topRadial
        top_data=np.interp(radius,s.r,profile)*1e6; top_data[radius>c.radius]=np.nan
        im=top.imshow(top_data,extent=[-c.radius*1000,c.radius*1000,-c.radius*1000,c.radius*1000],origin="lower",cmap=self.cmap,vmin=-top_limit,vmax=top_limit)
        self.fig.colorbar(im,ax=top,shrink=.8,label="µm")
        from matplotlib.patches import Circle
        top.add_patch(Circle((0,0),c.radius*1000,fill=False,color="black",lw=1))
        if not container: top.add_patch(Circle((0,0),c.sourceRadius*1000,fill=False,color="black",ls="--"))
        qa=np.linspace(-c.radius,c.radius,13); qx,qy=np.meshgrid(qa,qa); qr=np.hypot(qx,qy)
        valid=(qr<c.radius)&(qr>0); radial=np.interp(qr,s.r,v.topRadial)
        top.quiver(qx[valid]*1000,qy[valid]*1000,radial[valid]*qx[valid]/qr[valid]*arrow,radial[valid]*qy[valid]/qr[valid]*arrow,angles="xy",scale_units="xy",scale=1,width=.003)
        top.set(xlabel="x (mm)",ylabel="y (mm)",title=f"Top view | depth {v.depth*1000:.1f} mm\n{self.value('topColor')} (µm)",aspect="equal")
        drive.plot(s.driveTime*1000,s.drive*(c.containerAmplitude*1e6 if container else c.pressure))
        drive.set(xlabel="Time (ms)",ylabel="µm" if container else "Pa",title="Container motion" if container else "Center normal pressure"); drive.grid(True,alpha=.3)
        dist=np.linspace(0,max(c.height,c.radius),200); att.plot(dist*1000,np.exp(-s.properties.alpha*dist))
        att.set(xlabel="Propagation distance (mm)",ylabel="Amplitude / initial",title="Intrinsic plane shear decay at f₀"); att.grid(True,alpha=.3)
        self.canvas.draw_idle()
        alias="CAMERA ALIASING RISK" if q.aliasRisk else "Below camera Nyquist limit"
        self.note.setText(f"{alias}: {q.fps:g} fps; Nyquist {q.nyquist:g} Hz; highest modeled {q.maxFrequency:g} Hz; {q.samplesPerCentralCycle:.2f} frames / cycle.\nPlayback is slowed. Camera sampling is displacement sampling, not an optical/MRI acquisition model.\n"+
            ("Container-relative view subtracts rigid translation; it is not a pure shear-wave filter. Input is actual container motion, not gun stroke." if container else "Top pressure disk: matched exterior, no side/bottom wall reflections. Slow field retains surface and shear response."))
        self.note.setStyleSheet("color:#b04000;" if q.aliasRisk else "color:#253440;")

    def export(self,folder):
        if self.s is None or self.dirty or self.busy: raise ValueError("Update fields before saving")
        folder=Path(folder); folder.mkdir(parents=True,exist_ok=True)
        view=dict(time=self.frame_time,depth_mm=self.value("depth"),component=self.value("component"),
                  topColor=self.value("topColor"),sideColor=self.value("sideColor"),fps=self.fps.value(),sampling=self.sampling.currentText())
        save_simulation(self.s,folder,view)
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
