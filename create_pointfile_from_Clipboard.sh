#!/usr/bin/env bash

PLUGIN_NAME="clipboard_points_plugin"
TARGET_DIR="$(pwd)/$PLUGIN_NAME"

echo "Creating PRO QGIS plugin..."

mkdir -p "$TARGET_DIR"

# -------------------------------
# __init__.py
# -------------------------------
cat <<EOF > "$TARGET_DIR/__init__.py"
def classFactory(iface):
    from .clipboard_points_plugin import ClipboardPointsPlugin
    return ClipboardPointsPlugin(iface)
EOF

# -------------------------------
# metadata.txt
# -------------------------------
cat <<EOF > "$TARGET_DIR/metadata.txt"
[general]
name=Clipboard to Point Layer (Pro)
description=Create point layer from clipboard with validation & batching
version=2.0
qgisMinimumVersion=4.0
author=GIS LAB
email=na
icon=icon.png
EOF

# -------------------------------
# main plugin
# -------------------------------
cat <<EOF > "$TARGET_DIR/clipboard_points_plugin.py"
from qgis.PyQt.QtWidgets import QAction
from qgis.PyQt.QtGui import QIcon
import os

from .dialog import run_tool


class ClipboardPointsPlugin:

    def __init__(self, iface):
        self.iface = iface
        self.toolbar = None
        self.action = None

    def initGui(self):
        # 🔹 Create a new toolbar
        self.toolbar = self.iface.addToolBar("Clipboard Tools")
        self.toolbar.setObjectName("ClipboardToolsToolbar")

        # 🔹 Icon path
        icon_path = os.path.join(os.path.dirname(__file__), "icon.png")

        # 🔹 Create action
        self.action = QAction(
            QIcon(icon_path),
            "Clipboard → Points (Pro)",
            self.iface.mainWindow()
        )

        self.action.triggered.connect(self.run)

        # 🔹 Add ONLY to your toolbar
        self.toolbar.addAction(self.action)

        # (optional) still keep menu
        self.iface.addPluginToMenu("&Clipboard Tools", self.action)

    def unload(self):
        # Remove action
        if self.toolbar:
            self.toolbar.removeAction(self.action)
            del self.toolbar

        self.iface.removePluginMenu("&Clipboard Tools", self.action)

    def run(self):
        run_tool(self.iface)
EOF

# -------------------------------
# dialog.py (PRO VERSION)
# -------------------------------
cat <<'EOF' > "$TARGET_DIR/dialog.py"
import pandas as pd
from qgis.core import *
from qgis.PyQt.QtWidgets import *
from qgis.PyQt.QtCore import QVariant, QSettings


# =========================================================
# SETTINGS
# =========================================================
SETTINGS_KEY = "ClipboardPointsPlugin"


def load_settings():
    s = QSettings()
    return {
        "name": s.value(f"{SETTINGS_KEY}/name", "Points"),
        "crs": s.value(f"{SETTINGS_KEY}/crs", "EPSG:4326"),
        "path": s.value(f"{SETTINGS_KEY}/path", ""),
        "lat": s.value(f"{SETTINGS_KEY}/lat", ""),
        "lon": s.value(f"{SETTINGS_KEY}/lon", "")
    }


def save_settings(values):
    s = QSettings()
    for k, v in values.items():
        s.setValue(f"{SETTINGS_KEY}/{k}", v)


# =========================================================
# DATA
# =========================================================
def read_clipboard(iface):
    try:
        df = pd.read_clipboard(sep='\t')

        if df.empty:
            raise ValueError("Clipboard is empty")

        if len(df.columns) < 2:
            raise ValueError("Need at least 2 columns")

        return df

    except Exception as e:
        iface.messageBar().pushWarning("Clipboard Error", str(e))
        return None



def detect_lat_lon(columns):
    columns = list(columns)

    lat_keys = ['lat', 'latitude']
    lon_keys = ['lon', 'long', 'longitude']

    lat = next((c for c in columns if any(k in c.lower() for k in lat_keys)), columns[0])
    lon = next((c for c in columns if any(k in c.lower() for k in lon_keys)), columns[1])

    return lat, lon


def is_valid_coord(lat, lon):
    try:
        lat = float(lat)
        lon = float(lon)
        return -90 <= lat <= 90 and -180 <= lon <= 180
    except:
        return False
    


# =========================================================
# UI
# =========================================================
def show_dialog(df, lat_def, lon_def):

    settings = load_settings()

    class Form(QDialog):
        def __init__(self):
            super().__init__()
            self.setWindowTitle("Clipboard → Points")
            self.setMinimumWidth(400)

            layout = QFormLayout()

            self.lat = QComboBox()
            self.lon = QComboBox()
            self.lat.addItems(df.columns)
            self.lon.addItems(df.columns)

            self.lat.setCurrentText(settings["lat"] or lat_def)
            self.lon.setCurrentText(settings["lon"] or lon_def)

            self.name = QLineEdit(settings["name"])
            self.crs = QLineEdit(settings["crs"])
            self.path = QLineEdit(settings["path"])

            browse = QPushButton("Browse")
            browse.clicked.connect(self.browse)

            path_layout = QHBoxLayout()
            path_layout.addWidget(self.path)
            path_layout.addWidget(browse)

            layout.addRow("Latitude", self.lat)
            layout.addRow("Longitude", self.lon)
            layout.addRow("Layer Name", self.name)
            layout.addRow("CRS", self.crs)
            layout.addRow("Output (optional)", path_layout)

            buttons = QDialogButtonBox(
                QDialogButtonBox.StandardButton.Ok |
                QDialogButtonBox.StandardButton.Cancel
            )
            buttons.accepted.connect(self.accept)
            buttons.rejected.connect(self.reject)

            layout.addRow(buttons)
            self.setLayout(layout)

        def browse(self):
            p, _ = QFileDialog.getSaveFileName(self, "", "", "*.gpkg")
            if p:
                if not p.endswith(".gpkg"):
                    p += ".gpkg"
                self.path.setText(p)

    dlg = Form()

    if dlg.exec() != QDialog.DialogCode.Accepted:
        return None

    result = {
        "lat": dlg.lat.currentText(),
        "lon": dlg.lon.currentText(),
        "name": dlg.name.text().strip(),
        "crs": dlg.crs.text().strip(),
        "path": dlg.path.text().strip()
    }

    save_settings(result)

    return result


# =========================================================
# LAYER
# =========================================================
def create_fields(df, lat_col, lon_col):
    fields = QgsFields()

    for col in df.columns:
        if col in (lat_col, lon_col):
            continue

        if df[col].dtype == 'int64':
            fields.append(QgsField(col, QVariant.Int))
        elif df[col].dtype == 'float64':
            fields.append(QgsField(col, QVariant.Double))
        else:
            fields.append(QgsField(col, QVariant.String))

    return fields


def create_layer(fields, crs, path, name, iface):
    try:
        if path:
            options = QgsVectorFileWriter.SaveVectorOptions()
            options.driverName = "GPKG"
            options.layerName = name

            writer = QgsVectorFileWriter.create(
                path, fields, QgsWkbTypes.Point,
                QgsCoordinateReferenceSystem(crs),
                QgsCoordinateTransformContext(),
                options
            )

            if writer.hasError() != QgsVectorFileWriter.NoError:
                raise Exception(writer.errorMessage())

            return writer, True

        else:
            layer = QgsVectorLayer(f"Point?crs={crs}", name, "memory")
            provider = layer.dataProvider()
            provider.addAttributes(fields)
            layer.updateFields()

            return layer, False

    except Exception as e:
        iface.messageBar().pushCritical("Layer Error", str(e))
        return None, None


# =========================================================
# FEATURES
# =========================================================
def add_features(df, provider, fields, lat_col, lon_col):

    progress = QProgressDialog("Creating points...", "Cancel", 0, len(df))
    progress.setWindowTitle("Processing")
    progress.show()

    batch = []
    count, errors = 0, 0

    for i, row in df.iterrows():

        if progress.wasCanceled():
            break

        if not is_valid_coord(row[lat_col], row[lon_col]):
            errors += 1
            continue

        try:
            f = QgsFeature(fields)
            f.setGeometry(QgsGeometry.fromPointXY(
                QgsPointXY(float(row[lon_col]), float(row[lat_col]))
            ))

            for col in df.columns:
                if col not in (lat_col, lon_col):
                    val = row[col]
                    f[col] = None if pd.isna(val) else val

            batch.append(f)

            if len(batch) >= 1000:
                provider.addFeatures(batch)
                batch.clear()

            count += 1

        except:
            errors += 1

        progress.setValue(i)

    if batch:
        provider.addFeatures(batch)

    progress.close()

    return count, errors


# =========================================================
# FINALIZE
# =========================================================
def finalize_layer(obj, is_writer, path, name, iface):
    if is_writer:
        del obj
        layer = QgsVectorLayer(f"{path}|layername={name}", name, "ogr")
    else:
        layer = obj

    if layer.isValid():
        QgsProject.instance().addMapLayer(layer)
        return True
    else:
        iface.messageBar().pushCritical("Error", "Layer creation failed")
        return False


# =========================================================
# MAIN
# =========================================================
def run_tool(iface):
    try:
        df = read_clipboard(iface)
        if df is None:
            return
        
        # ===============================
        # 🔥 PRE-CHECK LAT/LON COLUMNS
        # ===============================
        lat_keys = ['lat', 'latitude', 'y']
        lon_keys = ['lon', 'long', 'longitude', 'x']

        lat_cols = [c for c in df.columns if any(k in c.lower() for k in lat_keys)]
        lon_cols = [c for c in df.columns if any(k in c.lower() for k in lon_keys)]

        if not lat_cols or not lon_cols:
            iface.messageBar().pushWarning(
                "Invalid Data",
                "No latitude/longitude columns found in clipboard data."
            )
            return

        lat_def, lon_def = detect_lat_lon(df.columns)

        params = show_dialog(df, lat_def, lon_def)
        if params is None:
            return

        # ===============================
        # VALIDATION (IMPORTANT)
        # ===============================
        if params["lat"] == params["lon"]:
            iface.messageBar().pushWarning(
                "Input Error",
                "Latitude and Longitude cannot be the same"
            )
            return

        # check sample values
        sample = df.head(10)
        valid = False

        for _, r in sample.iterrows():
            try:
                lat = float(r[params["lat"]])
                lon = float(r[params["lon"]])
                if -90 <= lat <= 90 and -180 <= lon <= 180:
                    valid = True
                    break
            except:
                continue

        if not valid:
            iface.messageBar().pushWarning(
                "Invalid Coordinates",
                "Selected columns don’t look like lat/lon. Try different columns."
            )
            return

        # ===============================
        # PROCESSING
        # ===============================
        fields = create_fields(df, params["lat"], params["lon"])

        obj, is_writer = create_layer(
            fields,
            params["crs"],
            params["path"],
            params["name"],
            iface
        )
        if obj is None:
            return

        provider = obj if is_writer else obj.dataProvider()

        count, errors = add_features(
            df, provider, fields,
            params["lat"], params["lon"]
        )

        if finalize_layer(obj, is_writer, params["path"], params["name"], iface):
            iface.messageBar().pushSuccess(
                "Success",
                f"{count} points created, {errors} skipped"
            )

    except Exception as e:
        iface.messageBar().pushCritical("Plugin Error", str(e))

EOF

touch "$TARGET_DIR/icon.png"

echo "✅ PRO plugin created at: $TARGET_DIR"
