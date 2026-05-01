# Qgis_Automation
repository for qqis automation scripts

# 📌 Clipboard to Point Layer (Pro)

A professional QGIS plugin to quickly create a **point layer from clipboard data** with validation, smart defaults, and high-performance feature insertion.

---

## 🚀 Features

* 📋 Read tabular data directly from clipboard
* 📍 Create point layers from Latitude/Longitude columns
* 🧠 Auto-detect coordinate columns
* ⚙️ Persistent user settings (CRS, layer name, paths)
* ⚡ Batch feature insertion for large datasets
* 📊 Progress dialog with cancel support
* 🧪 Validation for coordinate correctness
* 💾 Export to GeoPackage or create temporary memory layer
* 🧰 Custom toolbar integration

---

## 📂 Plugin Structure

```
clipboard_points_plugin/
│
├── __init__.py
├── metadata.txt
├── clipboard_points_plugin.py   # Main plugin entry
├── dialog.py                    # Core logic & UI
└── icon.png
```

---

## 🛠️ Installation

### Option 1 — Manual

1. Copy the plugin folder to:

```
C:\Users\<your-user>\AppData\Roaming\QGIS\QGIS4\profiles\default\python\plugins\
```

2. Restart QGIS
3. Enable plugin from:

   ```
   Plugins → Manage and Install Plugins
   ```

---

### Option 2 — Using Script

Run the provided scaffold script:

```bash
bash create_qgis_plugin.sh
```

---

## ▶️ Usage

1. Copy tabular data (e.g. from Excel) with columns like:

```
LATITUDE    LONGITUDE    NAME
26.9124     75.7873      Jaipur
```

2. Click toolbar button:

```
Clipboard → Points (Pro)
```

3. Configure:

   * Latitude column
   * Longitude column
   * CRS (default: EPSG:4326)
   * Output file (optional)

4. Click **OK**

---

## ⚠️ Validation Rules

The plugin ensures:

* Minimum 2 columns required
* Latitude ≠ Longitude column
* Coordinates must satisfy:

  * Latitude → `-90 to 90`
  * Longitude → `-180 to 180`

Invalid data is skipped with summary reporting.

---

## 🧠 Smart Behavior

### Auto Detection

* Detects columns containing:

  * `lat`, `latitude`
  * `lon`, `longitude`, `long`

### Settings Persistence

Remembers:

* Last used CRS
* Output path
* Selected columns
* Layer name

---

## 📊 Performance

* Uses **batch insertion (1000 features)** for speed
* Handles large datasets efficiently
* Includes progress bar with cancel option

---

## 🧩 Toolbar Integration

Creates a dedicated toolbar:

```
Clipboard Tools
```

with a single action:

```
Clipboard → Points (Pro)
```

---

## ❗ Common Issues

### ❌ Dialog opens but wrong column selected

* Caused by saved settings or weak detection
* Fix by resetting settings

```python
from qgis.PyQt.QtCore import QSettings
QSettings().remove("ClipboardPointsPlugin")
```

---

### ❌ "No latitude/longitude columns found"

* Ensure column names contain:

  * `lat`, `latitude`, `lon`, `longitude`
* Case-insensitive

---

### ❌ No output layer created

* Check CRS validity
* Verify coordinate values are numeric

---

## 🔧 Development Notes

* Written using PyQGIS + PyQt
* Modular architecture:

  * Data handling
  * UI
  * Processing
  * Layer creation

---

## 📈 Future Improvements

* 🔍 Smarter coordinate detection (value-based)
* 📊 Preview table before import
* 🧭 CRS auto-detection (UTM/WGS84)
* ⚙️ Dedicated settings panel
* 🧾 Logging panel

---

## 👨‍💻 Author

**GIS LAB**

---

## 📜 License

Free for internal and educational use. Customize as needed.

---
