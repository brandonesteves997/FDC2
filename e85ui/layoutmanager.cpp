#include "layoutmanager.h"
#include "config.h"
#include "thememanager.h"
#include "vehiclestate.h"

#include <algorithm>
#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSaveFile>
#include <QSet>
#include <QStringList>
#include <QtGlobal>

namespace {
const QStringList kRegions{"top", "left", "right", "bottom", "free"};
const QStringList kTypes{"rpm", "speed", "coolant", "oil", "fuel", "volt", "throttle", "boost",
                         "clock", "obc", "lamps", "roof", "zcar", "carplay", "volume", "gforce", "controls", "laptimer", "gear",
                         "shape", "camera"};      // S3: boost gauge, a plain shape, an always-on camera picture
const QStringList kShapes{"", "rect", "slant", "slantr", "pod", "podv", "pill", "notch", "notchr", "chevr", "chevl", "cap", "cup",
                           "diamond", "oval", "halfl", "halfr", "vcutl", "vcutr",
                           "octagon", "chamfer", "trapup", "trapdown", "triangle", "shield", "tab", "ticket"};   // S3: more shapes
bool isBuiltinKey(const QString &key);
const QStringList kStyles{"dial", "bar", "digital", "text", "arc", "segments", "vbar", "spark", "minimal"};
const QStringList kGaugeTypes{"rpm", "speed", "coolant", "oil", "fuel", "volt", "throttle", "boost"};

struct Builtin { const char *key; const char *json; };
const Builtin kBuiltins[] = {
    { "bmw_cluster", R"JSON({
 "name": "BMW Live Cockpit",
 "version": 1,
 "wing_fraction": 0.27,
 "stage": "free",
 "widgets": [
  {
   "id": "speed",
   "type": "speed",
   "style": "dial",
   "region": "free",
   "weight": 1,
   "x": 0.02,
   "y": 0.03,
   "w": 0.25,
   "h": 0.76,
   "bare": true,
   "z": 0,
   "cluster": {
    "needle": "blade",
    "scale": "none",
    "glow": "soft",
    "startup": "sweep",
    "ease": "smooth",
    "bg": "plain",
    "texture": "none",
    "bezel": "none",
    "depth": "rich",
    "digv": "split",
    "textv": "plain",
    "glass": "soft",
    "art": "vecbmw"
   },
   "lim": {
    "max": 160,
    "divs": 8
   }
  },
  {
   "id": "fuel",
   "type": "fuel",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.02,
   "y": 0.82,
   "w": 0.25,
   "h": 0.07,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "line",
    "barmarks": "ticks",
    "bartrack": "outline",
    "digv": "plain",
    "textv": "caps",
    "depth": "soft"
   },
   "lim": {
    "low": 15
   }
  },
  {
   "id": "lamps",
   "type": "lamps",
   "region": "free",
   "weight": 1,
   "x": 0.02,
   "y": 0.91,
   "w": 0.25,
   "h": 0.08,
   "bare": true,
   "z": 0
  },
  {
   "id": "carplay",
   "type": "carplay",
   "region": "free",
   "weight": 1,
   "x": 0.3,
   "y": 0.04,
   "w": 0.4,
   "h": 0.78,
   "bare": false,
   "z": 0,
   "shape": "notch",
   "cols": {
    "cardBorder": "#FF7A1A"
   }
  },
  {
   "id": "clock",
   "type": "clock",
   "region": "free",
   "weight": 1,
   "x": 0.3,
   "y": 0.85,
   "w": 0.12,
   "h": 0.13,
   "bare": true,
   "z": 0
  },
  {
   "id": "coolant",
   "type": "coolant",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.43,
   "y": 0.86,
   "w": 0.13,
   "h": 0.1,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "line",
    "barmarks": "ticks",
    "bartrack": "outline",
    "digv": "plain",
    "textv": "caps",
    "depth": "soft"
   }
  },
  {
   "id": "oil",
   "type": "oil",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.57,
   "y": 0.86,
   "w": 0.13,
   "h": 0.1,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "line",
    "barmarks": "ticks",
    "bartrack": "outline",
    "digv": "plain",
    "textv": "caps",
    "depth": "soft"
   }
  },
  {
   "id": "rpm",
   "type": "rpm",
   "style": "dial",
   "region": "free",
   "weight": 1,
   "x": 0.73,
   "y": 0.03,
   "w": 0.25,
   "h": 0.76,
   "bare": true,
   "z": 0,
   "cluster": {
    "needle": "blade",
    "scale": "none",
    "glow": "soft",
    "startup": "sweep",
    "ease": "smooth",
    "bg": "plain",
    "texture": "none",
    "bezel": "none",
    "depth": "rich",
    "digv": "split",
    "textv": "plain",
    "glass": "soft",
    "art": "vecbmw"
   },
   "lim": {
    "red": 6500,
    "divs": 7,
    "inv": true
   }
  },
  {
   "id": "volt",
   "type": "volt",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.73,
   "y": 0.82,
   "w": 0.25,
   "h": 0.07,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "line",
    "barmarks": "ticks",
    "bartrack": "outline",
    "digv": "plain",
    "textv": "caps",
    "depth": "soft"
   }
  },
  {
   "id": "obc",
   "type": "obc",
   "region": "free",
   "weight": 1,
   "x": 0.73,
   "y": 0.91,
   "w": 0.25,
   "h": 0.08,
   "bare": true,
   "z": 0
  }
 ]
}
)JSON" },
    { "bmw_sport", R"JSON({
 "name": "BMW Sport Drive",
 "version": 1,
 "wing_fraction": 0.27,
 "stage": "free",
 "widgets": [
  {
   "id": "speed",
   "type": "speed",
   "style": "dial",
   "region": "free",
   "weight": 1,
   "x": 0.02,
   "y": 0.03,
   "w": 0.26,
   "h": 0.88,
   "bare": true,
   "z": 0,
   "cluster": {
    "needle": "blade",
    "scale": "none",
    "glow": "strong",
    "startup": "sweep_fast",
    "ease": "snappy",
    "bg": "carbon",
    "texture": "none",
    "bezel": "none",
    "depth": "rich",
    "digv": "split",
    "textv": "caps",
    "glass": "soft",
    "vignette": "soft",
    "art": "vecbmw"
   },
   "lim": {
    "max": 160,
    "divs": 8
   },
   "cols": {
    "pattern": "#22FFFFFF"
   }
  },
  {
   "id": "rpm",
   "type": "rpm",
   "style": "dial",
   "region": "free",
   "weight": 1,
   "x": 0.72,
   "y": 0.03,
   "w": 0.26,
   "h": 0.88,
   "bare": true,
   "z": 0,
   "cluster": {
    "needle": "blade",
    "scale": "none",
    "glow": "strong",
    "startup": "sweep_fast",
    "ease": "snappy",
    "bg": "carbon",
    "texture": "none",
    "bezel": "none",
    "depth": "rich",
    "digv": "split",
    "textv": "caps",
    "glass": "soft",
    "vignette": "soft",
    "art": "vecbmw",
    "shift": "leds"
   },
   "lim": {
    "red": 6500,
    "divs": 7,
    "inv": true,
    "max": 7200
   },
   "cols": {
    "pattern": "#22FFFFFF"
   }
  },
  {
   "id": "gforce",
   "type": "gforce",
   "region": "free",
   "weight": 1,
   "x": 0.33,
   "y": 0.03,
   "w": 0.34,
   "h": 0.55,
   "bare": true,
   "z": 0,
   "cluster": {
    "gdesign": "hud"
   }
  },
  {
   "id": "gear",
   "type": "gear",
   "region": "free",
   "weight": 1,
   "x": 0.36,
   "y": 0.62,
   "w": 0.1,
   "h": 0.34,
   "bare": true,
   "z": 0
  },
  {
   "id": "coolant",
   "type": "coolant",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.49,
   "y": 0.62,
   "w": 0.19,
   "h": 0.13,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "slant",
    "barmarks": "ticks",
    "bartrack": "filled",
    "digv": "split",
    "textv": "caps",
    "depth": "rich",
    "startup": "sweep_fast"
   }
  },
  {
   "id": "oil",
   "type": "oil",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.49,
   "y": 0.78,
   "w": 0.19,
   "h": 0.13,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "slant",
    "barmarks": "ticks",
    "bartrack": "filled",
    "digv": "split",
    "textv": "caps",
    "depth": "rich",
    "startup": "sweep_fast"
   }
  },
  {
   "id": "lamps",
   "type": "lamps",
   "region": "free",
   "weight": 1,
   "x": 0.33,
   "y": 0.93,
   "w": 0.34,
   "h": 0.06,
   "bare": true,
   "z": 0
  }
 ]
}
)JSON" },
    { "bmw_eco", R"JSON({
 "name": "BMW Eco Pro",
 "version": 1,
 "wing_fraction": 0.27,
 "stage": "free",
 "widgets": [
  {
   "id": "clock",
   "type": "clock",
   "region": "free",
   "weight": 1,
   "x": 0.03,
   "y": 0.05,
   "w": 0.16,
   "h": 0.2,
   "bare": true,
   "z": 0
  },
  {
   "id": "obc",
   "type": "obc",
   "region": "free",
   "weight": 1,
   "x": 0.03,
   "y": 0.3,
   "w": 0.26,
   "h": 0.42,
   "bare": false,
   "z": 0,
   "shape": "pill",
   "cols": {
    "card": "#33FFFFFF",
    "cardBorder": "#6CB4FF"
   }
  },
  {
   "id": "speed",
   "type": "speed",
   "style": "digital",
   "region": "free",
   "weight": 1,
   "x": 0.33,
   "y": 0.06,
   "w": 0.34,
   "h": 0.52,
   "bare": true,
   "z": 0,
   "cluster": {
    "digv": "split",
    "textv": "plain"
   },
   "txt": {
    "size": 1.2
   }
  },
  {
   "id": "fuel",
   "type": "fuel",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.33,
   "y": 0.62,
   "w": 0.34,
   "h": 0.1,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "line",
    "barmarks": "ticks",
    "bartrack": "outline",
    "digv": "plain",
    "textv": "caps",
    "depth": "soft"
   },
   "lim": {
    "low": 15
   }
  },
  {
   "id": "coolant",
   "type": "coolant",
   "style": "digital",
   "region": "free",
   "weight": 1,
   "x": 0.33,
   "y": 0.78,
   "w": 0.104,
   "h": 0.16,
   "bare": true,
   "z": 0,
   "cluster": {
    "digv": "plain",
    "textv": "rule"
   }
  },
  {
   "id": "oil",
   "type": "oil",
   "style": "digital",
   "region": "free",
   "weight": 1,
   "x": 0.447,
   "y": 0.78,
   "w": 0.104,
   "h": 0.16,
   "bare": true,
   "z": 0,
   "cluster": {
    "digv": "plain",
    "textv": "rule"
   }
  },
  {
   "id": "volt",
   "type": "volt",
   "style": "digital",
   "region": "free",
   "weight": 1,
   "x": 0.563,
   "y": 0.78,
   "w": 0.104,
   "h": 0.16,
   "bare": true,
   "z": 0,
   "cluster": {
    "digv": "plain",
    "textv": "rule"
   }
  },
  {
   "id": "rpm",
   "type": "rpm",
   "style": "dial",
   "region": "free",
   "weight": 1,
   "x": 0.73,
   "y": 0.03,
   "w": 0.25,
   "h": 0.9,
   "bare": true,
   "z": 0,
   "cluster": {
    "needle": "blade",
    "scale": "none",
    "glow": "soft",
    "startup": "sweep",
    "ease": "smooth",
    "bg": "plain",
    "texture": "none",
    "bezel": "none",
    "depth": "soft",
    "digv": "split",
    "textv": "plain",
    "glass": "soft",
    "art": "vecbmw"
   },
   "lim": {
    "red": 6500,
    "divs": 7,
    "inv": true
   }
  },
  {
   "id": "lamps",
   "type": "lamps",
   "region": "free",
   "weight": 1,
   "x": 0.03,
   "y": 0.8,
   "w": 0.26,
   "h": 0.14,
   "bare": true,
   "z": 0
  }
 ]
}
)JSON" },
    { "audi_classic", R"JSON({
 "name": "Audi Classic View",
 "version": 1,
 "wing_fraction": 0.27,
 "stage": "free",
 "widgets": [
  {
   "id": "rpm",
   "type": "rpm",
   "style": "dial",
   "region": "free",
   "weight": 1,
   "x": 0.02,
   "y": 0.02,
   "w": 0.27,
   "h": 0.94,
   "bare": true,
   "z": 0,
   "cluster": {
    "needle": "blade",
    "scale": "numbers",
    "glow": "soft",
    "startup": "sweep",
    "ease": "smooth",
    "bg": "brushed",
    "texture": "none",
    "bezel": "ring",
    "depth": "rich",
    "digv": "split",
    "textv": "plain",
    "glass": "soft",
    "vignette": "soft",
    "art": "vecaudi"
   },
   "lim": {
    "red": 6500,
    "divs": 8
   },
   "cols": {
    "pattern": "#18FFFFFF"
   }
  },
  {
   "id": "speed",
   "type": "speed",
   "style": "dial",
   "region": "free",
   "weight": 1,
   "x": 0.71,
   "y": 0.02,
   "w": 0.27,
   "h": 0.94,
   "bare": true,
   "z": 0,
   "cluster": {
    "needle": "blade",
    "scale": "numbers",
    "glow": "soft",
    "startup": "sweep",
    "ease": "smooth",
    "bg": "brushed",
    "texture": "none",
    "bezel": "ring",
    "depth": "rich",
    "digv": "split",
    "textv": "plain",
    "glass": "soft",
    "vignette": "soft",
    "art": "vecaudi"
   },
   "lim": {
    "max": 160,
    "divs": 8
   },
   "cols": {
    "pattern": "#18FFFFFF"
   }
  },
  {
   "id": "carplay",
   "type": "carplay",
   "region": "free",
   "weight": 1,
   "x": 0.33,
   "y": 0.1,
   "w": 0.34,
   "h": 0.62,
   "bare": false,
   "z": 0,
   "shape": "rect"
  },
  {
   "id": "lamps",
   "type": "lamps",
   "region": "free",
   "weight": 1,
   "x": 0.33,
   "y": 0.76,
   "w": 0.34,
   "h": 0.08,
   "bare": true,
   "z": 0
  },
  {
   "id": "coolant",
   "type": "coolant",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.33,
   "y": 0.87,
   "w": 0.075,
   "h": 0.1,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "line",
    "barmarks": "ticks",
    "bartrack": "outline",
    "digv": "plain",
    "textv": "caps",
    "depth": "soft"
   }
  },
  {
   "id": "oil",
   "type": "oil",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.4175,
   "y": 0.87,
   "w": 0.075,
   "h": 0.1,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "line",
    "barmarks": "ticks",
    "bartrack": "outline",
    "digv": "plain",
    "textv": "caps",
    "depth": "soft"
   }
  },
  {
   "id": "fuel",
   "type": "fuel",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.505,
   "y": 0.87,
   "w": 0.075,
   "h": 0.1,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "line",
    "barmarks": "ticks",
    "bartrack": "outline",
    "digv": "plain",
    "textv": "caps",
    "depth": "soft"
   }
  },
  {
   "id": "volt",
   "type": "volt",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.5925,
   "y": 0.87,
   "w": 0.075,
   "h": 0.1,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "line",
    "barmarks": "ticks",
    "bartrack": "outline",
    "digv": "plain",
    "textv": "caps",
    "depth": "soft"
   }
  },
  {
   "id": "clock",
   "type": "clock",
   "region": "free",
   "weight": 1,
   "x": 0.33,
   "y": 0.01,
   "w": 0.12,
   "h": 0.08,
   "bare": true,
   "z": 0
  }
 ]
}
)JSON" },
    { "audi_infotainment", R"JSON({
 "name": "Audi Map View",
 "version": 1,
 "wing_fraction": 0.27,
 "stage": "free",
 "widgets": [
  {
   "id": "clock",
   "type": "clock",
   "region": "free",
   "weight": 1,
   "x": 0.02,
   "y": 0.04,
   "w": 0.18,
   "h": 0.18,
   "bare": true,
   "z": 0
  },
  {
   "id": "rpm",
   "type": "rpm",
   "style": "dial",
   "region": "free",
   "weight": 1,
   "x": 0.02,
   "y": 0.26,
   "w": 0.18,
   "h": 0.5,
   "bare": true,
   "z": 0,
   "cluster": {
    "needle": "blade",
    "scale": "ticks",
    "glow": "soft",
    "startup": "sweep",
    "ease": "smooth",
    "bg": "plain",
    "texture": "none",
    "bezel": "ring",
    "depth": "rich",
    "digv": "split",
    "textv": "plain",
    "glass": "soft",
    "art": "vecaudi"
   },
   "lim": {
    "red": 6500,
    "divs": 8
   }
  },
  {
   "id": "fuel",
   "type": "fuel",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.02,
   "y": 0.8,
   "w": 0.18,
   "h": 0.07,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "line",
    "barmarks": "ticks",
    "bartrack": "outline",
    "digv": "plain",
    "textv": "caps",
    "depth": "soft"
   },
   "lim": {
    "low": 15
   }
  },
  {
   "id": "coolant",
   "type": "coolant",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.02,
   "y": 0.9,
   "w": 0.18,
   "h": 0.07,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "line",
    "barmarks": "ticks",
    "bartrack": "outline",
    "digv": "plain",
    "textv": "caps",
    "depth": "soft"
   }
  },
  {
   "id": "carplay",
   "type": "carplay",
   "region": "free",
   "weight": 1,
   "x": 0.22,
   "y": 0.03,
   "w": 0.56,
   "h": 0.8,
   "bare": false,
   "z": 0,
   "shape": "rect"
  },
  {
   "id": "lamps",
   "type": "lamps",
   "region": "free",
   "weight": 1,
   "x": 0.22,
   "y": 0.87,
   "w": 0.56,
   "h": 0.1,
   "bare": true,
   "z": 0
  },
  {
   "id": "obc",
   "type": "obc",
   "region": "free",
   "weight": 1,
   "x": 0.8,
   "y": 0.04,
   "w": 0.18,
   "h": 0.18,
   "bare": true,
   "z": 0
  },
  {
   "id": "speed",
   "type": "speed",
   "style": "dial",
   "region": "free",
   "weight": 1,
   "x": 0.8,
   "y": 0.26,
   "w": 0.18,
   "h": 0.5,
   "bare": true,
   "z": 0,
   "cluster": {
    "needle": "blade",
    "scale": "ticks",
    "glow": "soft",
    "startup": "sweep",
    "ease": "smooth",
    "bg": "plain",
    "texture": "none",
    "bezel": "ring",
    "depth": "rich",
    "digv": "split",
    "textv": "plain",
    "glass": "soft",
    "art": "vecaudi"
   },
   "lim": {
    "max": 160,
    "divs": 8
   }
  },
  {
   "id": "oil",
   "type": "oil",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.8,
   "y": 0.8,
   "w": 0.18,
   "h": 0.07,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "line",
    "barmarks": "ticks",
    "bartrack": "outline",
    "digv": "plain",
    "textv": "caps",
    "depth": "soft"
   }
  },
  {
   "id": "volt",
   "type": "volt",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.8,
   "y": 0.9,
   "w": 0.18,
   "h": 0.07,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "line",
    "barmarks": "ticks",
    "bartrack": "outline",
    "digv": "plain",
    "textv": "caps",
    "depth": "soft"
   }
  }
 ]
}
)JSON" },
    { "audi_performance", R"JSON({
 "name": "Audi Performance View",
 "version": 1,
 "wing_fraction": 0.27,
 "stage": "free",
 "widgets": [
  {
   "id": "rpm",
   "type": "rpm",
   "style": "dial",
   "region": "free",
   "weight": 1,
   "x": 0.325,
   "y": 0.0,
   "w": 0.35,
   "h": 1.0,
   "bare": true,
   "z": 0,
   "cluster": {
    "dialv": "round",
    "needle": "blade",
    "scale": "numbers",
    "glow": "soft",
    "startup": "sweep_fast",
    "ease": "snappy",
    "bg": "brushed",
    "texture": "none",
    "bezel": "double",
    "depth": "rich",
    "digv": "split",
    "textv": "caps",
    "glass": "soft",
    "vignette": "soft",
    "shift": "bar",
    "trail": "short",
    "peak": "on"
   },
   "lim": {
    "red": 6500,
    "divs": 8
   },
   "cols": {
    "pattern": "#18FFFFFF"
   }
  },
  {
   "id": "speed",
   "type": "speed",
   "style": "digital",
   "region": "free",
   "weight": 1,
   "x": 0.425,
   "y": 0.33,
   "w": 0.15,
   "h": 0.22,
   "bare": true,
   "z": 2,
   "cluster": {
    "digv": "plain",
    "textv": "caps"
   },
   "txt": {
    "size": 1.3
   }
  },
  {
   "id": "gear",
   "type": "gear",
   "region": "free",
   "weight": 1,
   "x": 0.455,
   "y": 0.58,
   "w": 0.09,
   "h": 0.2,
   "bare": true,
   "z": 2
  },
  {
   "id": "gforce",
   "type": "gforce",
   "region": "free",
   "weight": 1,
   "x": 0.03,
   "y": 0.03,
   "w": 0.27,
   "h": 0.52,
   "bare": true,
   "z": 0,
   "cluster": {
    "gdesign": "radar"
   }
  },
  {
   "id": "laptimer",
   "type": "laptimer",
   "region": "free",
   "weight": 1,
   "x": 0.03,
   "y": 0.6,
   "w": 0.27,
   "h": 0.36,
   "bare": false,
   "z": 0,
   "shape": "rect"
  },
  {
   "id": "oil",
   "type": "oil",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.7,
   "y": 0.04,
   "w": 0.27,
   "h": 0.18,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "line",
    "barmarks": "ticks",
    "bartrack": "outline",
    "digv": "plain",
    "textv": "caps",
    "depth": "soft"
   }
  },
  {
   "id": "coolant",
   "type": "coolant",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.7,
   "y": 0.26,
   "w": 0.27,
   "h": 0.18,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "line",
    "barmarks": "ticks",
    "bartrack": "outline",
    "digv": "plain",
    "textv": "caps",
    "depth": "soft"
   }
  },
  {
   "id": "fuel",
   "type": "fuel",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.7,
   "y": 0.48,
   "w": 0.27,
   "h": 0.18,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "line",
    "barmarks": "ticks",
    "bartrack": "outline",
    "digv": "plain",
    "textv": "caps",
    "depth": "soft"
   }
  },
  {
   "id": "volt",
   "type": "volt",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.7,
   "y": 0.7,
   "w": 0.27,
   "h": 0.18,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "line",
    "barmarks": "ticks",
    "bartrack": "outline",
    "digv": "plain",
    "textv": "caps",
    "depth": "soft"
   }
  },
  {
   "id": "lamps",
   "type": "lamps",
   "region": "free",
   "weight": 1,
   "x": 0.7,
   "y": 0.92,
   "w": 0.27,
   "h": 0.07,
   "bare": true,
   "z": 0
  }
 ]
}
)JSON" },
    { "ferrari_rosso", R"JSON({
 "name": "Ferrari Rosso",
 "version": 1,
 "wing_fraction": 0.27,
 "stage": "free",
 "widgets": [
  {
   "id": "rpm",
   "type": "rpm",
   "style": "dial",
   "region": "free",
   "weight": 1,
   "x": 0.3,
   "y": 0.0,
   "w": 0.4,
   "h": 1.0,
   "bare": true,
   "z": 0,
   "cluster": {
    "art": "vecferrari",
    "dialv": "round",
    "needle": "blade",
    "scale": "numbers",
    "glow": "soft",
    "startup": "sweep_fast",
    "ease": "snappy",
    "bg": "plain",
    "texture": "none",
    "bezel": "ring",
    "depth": "rich",
    "digv": "plain",
    "textv": "caps",
    "glass": "soft",
    "vignette": "curved",
    "shift": "leds",
    "peak": "on",
    "trail": "short"
   },
   "lim": {
    "red": 6500,
    "divs": 8,
    "max": 7200,
    "mark": 6000,
    "markCol": "#FFD400"
   },
   "cols": {
    "needle": "#FF2A1A"
   }
  },
  {
   "id": "speed",
   "type": "speed",
   "style": "digital",
   "region": "free",
   "weight": 1,
   "x": 0.435,
   "y": 0.28,
   "w": 0.13,
   "h": 0.22,
   "bare": true,
   "z": 2,
   "cluster": {
    "digv": "plain",
    "textv": "caps"
   },
   "txt": {
    "size": 1.4
   }
  },
  {
   "id": "gear",
   "type": "gear",
   "region": "free",
   "weight": 1,
   "x": 0.45,
   "y": 0.54,
   "w": 0.1,
   "h": 0.24,
   "bare": true,
   "z": 2
  },
  {
   "id": "coolant",
   "type": "coolant",
   "style": "dial",
   "region": "free",
   "weight": 1,
   "x": 0.04,
   "y": 0.08,
   "w": 0.2,
   "h": 0.4,
   "bare": true,
   "z": 0,
   "cluster": {
    "art": "vecferrari",
    "needle": "line",
    "scale": "ticks",
    "glow": "soft",
    "startup": "sweep",
    "ease": "smooth",
    "bg": "plain",
    "texture": "none",
    "bezel": "ring",
    "depth": "rich",
    "digv": "plain",
    "textv": "caps",
    "glass": "soft"
   }
  },
  {
   "id": "oil",
   "type": "oil",
   "style": "dial",
   "region": "free",
   "weight": 1,
   "x": 0.04,
   "y": 0.52,
   "w": 0.2,
   "h": 0.4,
   "bare": true,
   "z": 0,
   "cluster": {
    "art": "vecferrari",
    "needle": "line",
    "scale": "ticks",
    "glow": "soft",
    "startup": "sweep",
    "ease": "smooth",
    "bg": "plain",
    "texture": "none",
    "bezel": "ring",
    "depth": "rich",
    "digv": "plain",
    "textv": "caps",
    "glass": "soft"
   }
  },
  {
   "id": "fuel",
   "type": "fuel",
   "style": "dial",
   "region": "free",
   "weight": 1,
   "x": 0.76,
   "y": 0.08,
   "w": 0.2,
   "h": 0.4,
   "bare": true,
   "z": 0,
   "cluster": {
    "art": "vecferrari",
    "needle": "line",
    "scale": "ticks",
    "glow": "soft",
    "startup": "sweep",
    "ease": "smooth",
    "bg": "plain",
    "texture": "none",
    "bezel": "ring",
    "depth": "rich",
    "digv": "plain",
    "textv": "caps",
    "glass": "soft"
   },
   "lim": {
    "low": 15
   }
  },
  {
   "id": "volt",
   "type": "volt",
   "style": "dial",
   "region": "free",
   "weight": 1,
   "x": 0.76,
   "y": 0.52,
   "w": 0.2,
   "h": 0.4,
   "bare": true,
   "z": 0,
   "cluster": {
    "art": "vecferrari",
    "needle": "line",
    "scale": "ticks",
    "glow": "soft",
    "startup": "sweep",
    "ease": "smooth",
    "bg": "plain",
    "texture": "none",
    "bezel": "ring",
    "depth": "rich",
    "digv": "plain",
    "textv": "caps",
    "glass": "soft"
   }
  },
  {
   "id": "lamps",
   "type": "lamps",
   "region": "free",
   "weight": 1,
   "x": 0.04,
   "y": 0.93,
   "w": 0.2,
   "h": 0.06,
   "bare": true,
   "z": 0
  },
  {
   "id": "clock",
   "type": "clock",
   "region": "free",
   "weight": 1,
   "x": 0.76,
   "y": 0.93,
   "w": 0.2,
   "h": 0.06,
   "bare": true,
   "z": 0
  }
 ]
}
)JSON" },
    { "lamborghini_corsa", R"JSON({
 "name": "Lamborghini Corsa",
 "version": 1,
 "wing_fraction": 0.27,
 "stage": "free",
 "widgets": [
  {
   "id": "rpm",
   "type": "rpm",
   "style": "dial",
   "region": "free",
   "weight": 1,
   "x": 0.31,
   "y": 0.0,
   "w": 0.38,
   "h": 1.0,
   "bare": true,
   "z": 0,
   "cluster": {
    "art": "veclambo",
    "needle": "blade",
    "glow": "strong",
    "startup": "sweep_fast",
    "ease": "snappy",
    "bg": "hex",
    "texture": "none",
    "depth": "rich",
    "digv": "split",
    "textv": "caps",
    "glass": "soft",
    "shift": "leds"
   },
   "lim": {
    "red": 6500,
    "divs": 8,
    "max": 7200
   },
   "cols": {
    "pattern": "#2276FF00"
   }
  },
  {
   "id": "speed",
   "type": "speed",
   "style": "digital",
   "region": "free",
   "weight": 1,
   "x": 0.425,
   "y": 0.34,
   "w": 0.15,
   "h": 0.22,
   "bare": true,
   "z": 2,
   "cluster": {
    "digv": "split",
    "textv": "caps"
   },
   "txt": {
    "size": 1.3
   }
  },
  {
   "id": "gear",
   "type": "gear",
   "region": "free",
   "weight": 1,
   "x": 0.455,
   "y": 0.6,
   "w": 0.09,
   "h": 0.2,
   "bare": true,
   "z": 2
  },
  {
   "id": "gforce",
   "type": "gforce",
   "region": "free",
   "weight": 1,
   "x": 0.02,
   "y": 0.03,
   "w": 0.25,
   "h": 0.52,
   "bare": true,
   "z": 0,
   "cluster": {
    "gdesign": "hud"
   }
  },
  {
   "id": "laptimer",
   "type": "laptimer",
   "region": "free",
   "weight": 1,
   "x": 0.02,
   "y": 0.6,
   "w": 0.25,
   "h": 0.36,
   "bare": false,
   "z": 0,
   "shape": "vcutr",
   "cols": {
    "card": "#33000000",
    "cardBorder": "#8BE000"
   }
  },
  {
   "id": "coolant",
   "type": "coolant",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.74,
   "y": 0.04,
   "w": 0.24,
   "h": 0.15,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "blocks",
    "barmarks": "none",
    "bartrack": "filled",
    "digv": "split",
    "textv": "caps",
    "depth": "rich",
    "startup": "sweep_fast"
   }
  },
  {
   "id": "oil",
   "type": "oil",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.74,
   "y": 0.24,
   "w": 0.24,
   "h": 0.15,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "blocks",
    "barmarks": "none",
    "bartrack": "filled",
    "digv": "split",
    "textv": "caps",
    "depth": "rich",
    "startup": "sweep_fast"
   }
  },
  {
   "id": "fuel",
   "type": "fuel",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.74,
   "y": 0.44,
   "w": 0.24,
   "h": 0.15,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "blocks",
    "barmarks": "none",
    "bartrack": "filled",
    "digv": "split",
    "textv": "caps",
    "depth": "rich",
    "startup": "sweep_fast"
   }
  },
  {
   "id": "volt",
   "type": "volt",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.74,
   "y": 0.64,
   "w": 0.24,
   "h": 0.15,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "blocks",
    "barmarks": "none",
    "bartrack": "filled",
    "digv": "split",
    "textv": "caps",
    "depth": "rich",
    "startup": "sweep_fast"
   }
  },
  {
   "id": "lamps",
   "type": "lamps",
   "region": "free",
   "weight": 1,
   "x": 0.74,
   "y": 0.84,
   "w": 0.24,
   "h": 0.12,
   "bare": true,
   "z": 0
  }
 ]
}
)JSON" },
    { "lamborghini_strada", R"JSON({
 "name": "Lamborghini Strada",
 "version": 1,
 "wing_fraction": 0.27,
 "stage": "free",
 "widgets": [
  {
   "id": "rpm",
   "type": "rpm",
   "style": "dial",
   "region": "free",
   "weight": 1,
   "x": 0.02,
   "y": 0.03,
   "w": 0.27,
   "h": 0.9,
   "bare": true,
   "z": 0,
   "cluster": {
    "needle": "blade",
    "scale": "numbers",
    "glow": "soft",
    "startup": "sweep",
    "ease": "smooth",
    "bg": "carbon",
    "texture": "none",
    "bezel": "ring",
    "depth": "rich",
    "digv": "split",
    "textv": "caps",
    "glass": "soft",
    "art": "veclambo"
   },
   "lim": {
    "red": 6500,
    "divs": 8
   },
   "cols": {
    "pattern": "#22FFFFFF"
   }
  },
  {
   "id": "speed",
   "type": "speed",
   "style": "dial",
   "region": "free",
   "weight": 1,
   "x": 0.71,
   "y": 0.03,
   "w": 0.27,
   "h": 0.9,
   "bare": true,
   "z": 0,
   "cluster": {
    "needle": "blade",
    "scale": "numbers",
    "glow": "soft",
    "startup": "sweep",
    "ease": "smooth",
    "bg": "carbon",
    "texture": "none",
    "bezel": "ring",
    "depth": "rich",
    "digv": "split",
    "textv": "caps",
    "glass": "soft",
    "art": "veclambo"
   },
   "lim": {
    "max": 160,
    "divs": 8
   },
   "cols": {
    "pattern": "#22FFFFFF"
   }
  },
  {
   "id": "carplay",
   "type": "carplay",
   "region": "free",
   "weight": 1,
   "x": 0.31,
   "y": 0.04,
   "w": 0.38,
   "h": 0.66,
   "bare": false,
   "z": 0,
   "shape": "vcutr",
   "cols": {
    "cardBorder": "#8BE000"
   }
  },
  {
   "id": "gear",
   "type": "gear",
   "region": "free",
   "weight": 1,
   "x": 0.31,
   "y": 0.74,
   "w": 0.08,
   "h": 0.22,
   "bare": true,
   "z": 0
  },
  {
   "id": "lamps",
   "type": "lamps",
   "region": "free",
   "weight": 1,
   "x": 0.41,
   "y": 0.74,
   "w": 0.28,
   "h": 0.1,
   "bare": true,
   "z": 0
  },
  {
   "id": "coolant",
   "type": "coolant",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.41,
   "y": 0.87,
   "w": 0.09,
   "h": 0.1,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "line",
    "barmarks": "ticks",
    "bartrack": "outline",
    "digv": "plain",
    "textv": "caps",
    "depth": "soft"
   }
  },
  {
   "id": "oil",
   "type": "oil",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.505,
   "y": 0.87,
   "w": 0.09,
   "h": 0.1,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "line",
    "barmarks": "ticks",
    "bartrack": "outline",
    "digv": "plain",
    "textv": "caps",
    "depth": "soft"
   }
  },
  {
   "id": "fuel",
   "type": "fuel",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.6,
   "y": 0.87,
   "w": 0.09,
   "h": 0.1,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "line",
    "barmarks": "ticks",
    "bartrack": "outline",
    "digv": "plain",
    "textv": "caps",
    "depth": "soft"
   }
  }
 ]
}
)JSON" },
    { "gta6_vice", R"JSON({
 "name": "GTA 6 Vice Neon",
 "version": 1,
 "wing_fraction": 0.27,
 "stage": "free",
 "widgets": [
  {
   "id": "rpm",
   "type": "rpm",
   "style": "dial",
   "region": "free",
   "weight": 1,
   "x": 0.02,
   "y": 0.04,
   "w": 0.27,
   "h": 0.88,
   "bare": true,
   "z": 0,
   "cluster": {
    "needle": "line",
    "scale": "ticks",
    "glow": "strong",
    "startup": "sweep_fast",
    "ease": "snappy",
    "bg": "hex",
    "texture": "scan",
    "bezel": "ring",
    "depth": "soft",
    "digv": "split",
    "textv": "caps",
    "glass": "soft",
    "vignette": "soft",
    "shift": "ribbon",
    "trail": "long"
   },
   "lim": {
    "red": 6500,
    "divs": 8,
    "max": 7200
   },
   "cols": {
    "pattern": "#2200E5FF"
   }
  },
  {
   "id": "speed",
   "type": "speed",
   "style": "dial",
   "region": "free",
   "weight": 1,
   "x": 0.71,
   "y": 0.04,
   "w": 0.27,
   "h": 0.88,
   "bare": true,
   "z": 0,
   "cluster": {
    "needle": "line",
    "scale": "ticks",
    "glow": "strong",
    "startup": "sweep_fast",
    "ease": "snappy",
    "bg": "hex",
    "texture": "scan",
    "bezel": "ring",
    "depth": "soft",
    "digv": "split",
    "textv": "caps",
    "glass": "soft",
    "vignette": "soft",
    "shift": "off",
    "trail": "long"
   },
   "lim": {
    "max": 160,
    "divs": 8
   },
   "cols": {
    "pattern": "#22FF3D9A"
   }
  },
  {
   "id": "carplay",
   "type": "carplay",
   "region": "free",
   "weight": 1,
   "x": 0.31,
   "y": 0.05,
   "w": 0.38,
   "h": 0.66,
   "bare": false,
   "z": 0,
   "shape": "slant",
   "cols": {
    "cardBorder": "#FF3D9A"
   }
  },
  {
   "id": "gear",
   "type": "gear",
   "region": "free",
   "weight": 1,
   "x": 0.31,
   "y": 0.75,
   "w": 0.08,
   "h": 0.21,
   "bare": true,
   "z": 0
  },
  {
   "id": "clock",
   "type": "clock",
   "region": "free",
   "weight": 1,
   "x": 0.41,
   "y": 0.75,
   "w": 0.12,
   "h": 0.12,
   "bare": true,
   "z": 0
  },
  {
   "id": "lamps",
   "type": "lamps",
   "region": "free",
   "weight": 1,
   "x": 0.55,
   "y": 0.75,
   "w": 0.14,
   "h": 0.12,
   "bare": true,
   "z": 0
  },
  {
   "id": "coolant",
   "type": "coolant",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.41,
   "y": 0.89,
   "w": 0.09,
   "h": 0.08,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "slant",
    "barmarks": "ticks",
    "bartrack": "outline",
    "digv": "split",
    "textv": "caps",
    "depth": "soft",
    "glow": "soft"
   }
  },
  {
   "id": "oil",
   "type": "oil",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.505,
   "y": 0.89,
   "w": 0.09,
   "h": 0.08,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "slant",
    "barmarks": "ticks",
    "bartrack": "outline",
    "digv": "split",
    "textv": "caps",
    "depth": "soft",
    "glow": "soft"
   }
  },
  {
   "id": "fuel",
   "type": "fuel",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.6,
   "y": 0.89,
   "w": 0.09,
   "h": 0.08,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "slant",
    "barmarks": "ticks",
    "bartrack": "outline",
    "digv": "split",
    "textv": "caps",
    "depth": "soft",
    "glow": "soft"
   }
  }
 ]
}
)JSON" },
    { "forza_horizon", R"JSON({
 "name": "Forza Horizon HUD",
 "version": 1,
 "wing_fraction": 0.27,
 "stage": "free",
 "widgets": [
  {
   "id": "rpm",
   "type": "rpm",
   "style": "dial",
   "region": "free",
   "weight": 1,
   "x": 0.28,
   "y": 0.1,
   "w": 0.44,
   "h": 0.8,
   "bare": true,
   "z": 0,
   "cluster": {
    "needle": "blade",
    "scale": "numbers",
    "glow": "soft",
    "startup": "sweep_fast",
    "ease": "snappy",
    "bg": "plain",
    "texture": "none",
    "bezel": "none",
    "depth": "soft",
    "digv": "plain",
    "textv": "caps",
    "glass": "soft",
    "shift": "ribbon"
   },
   "lim": {
    "red": 6500,
    "divs": 8,
    "max": 7200
   }
  },
  {
   "id": "speed",
   "type": "speed",
   "style": "digital",
   "region": "free",
   "weight": 1,
   "x": 0.4,
   "y": 0.36,
   "w": 0.2,
   "h": 0.26,
   "bare": true,
   "z": 2,
   "cluster": {
    "digv": "plain",
    "textv": "caps"
   },
   "txt": {
    "size": 1.5
   }
  },
  {
   "id": "gear",
   "type": "gear",
   "region": "free",
   "weight": 1,
   "x": 0.455,
   "y": 0.64,
   "w": 0.09,
   "h": 0.22,
   "bare": true,
   "z": 2
  },
  {
   "id": "carplay",
   "type": "carplay",
   "region": "free",
   "weight": 1,
   "x": 0.02,
   "y": 0.04,
   "w": 0.24,
   "h": 0.5,
   "bare": false,
   "z": 0,
   "shape": "pill",
   "cols": {
    "cardBorder": "#FF7A00"
   }
  },
  {
   "id": "gforce",
   "type": "gforce",
   "region": "free",
   "weight": 1,
   "x": 0.02,
   "y": 0.58,
   "w": 0.24,
   "h": 0.38,
   "bare": true,
   "z": 0,
   "cluster": {
    "gdesign": "hud"
   }
  },
  {
   "id": "laptimer",
   "type": "laptimer",
   "region": "free",
   "weight": 1,
   "x": 0.74,
   "y": 0.04,
   "w": 0.24,
   "h": 0.3,
   "bare": false,
   "z": 0,
   "shape": "pill",
   "cols": {
    "cardBorder": "#1FB6FF"
   }
  },
  {
   "id": "coolant",
   "type": "coolant",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.74,
   "y": 0.4,
   "w": 0.24,
   "h": 0.13,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "line",
    "barmarks": "ticks",
    "bartrack": "outline",
    "digv": "plain",
    "textv": "caps",
    "depth": "soft"
   }
  },
  {
   "id": "oil",
   "type": "oil",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.74,
   "y": 0.56,
   "w": 0.24,
   "h": 0.13,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "line",
    "barmarks": "ticks",
    "bartrack": "outline",
    "digv": "plain",
    "textv": "caps",
    "depth": "soft"
   }
  },
  {
   "id": "fuel",
   "type": "fuel",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.74,
   "y": 0.72,
   "w": 0.24,
   "h": 0.13,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "line",
    "barmarks": "ticks",
    "bartrack": "outline",
    "digv": "plain",
    "textv": "caps",
    "depth": "soft"
   }
  },
  {
   "id": "lamps",
   "type": "lamps",
   "region": "free",
   "weight": 1,
   "x": 0.74,
   "y": 0.88,
   "w": 0.24,
   "h": 0.09,
   "bare": true,
   "z": 0
  }
 ]
}
)JSON" },
    { "nfs_heat", R"JSON({
 "name": "Need for Speed Heat",
 "version": 1,
 "wing_fraction": 0.27,
 "stage": "free",
 "widgets": [
  {
   "id": "rpm",
   "type": "rpm",
   "style": "dial",
   "region": "free",
   "weight": 1,
   "x": 0.02,
   "y": 0.04,
   "w": 0.46,
   "h": 0.7,
   "bare": true,
   "z": 0,
   "cluster": {
    "dialv": "step",
    "needle": "blade",
    "scale": "ticks",
    "glow": "strong",
    "startup": "sweep_fast",
    "ease": "snappy",
    "bg": "carbon",
    "texture": "none",
    "bezel": "none",
    "depth": "rich",
    "digv": "split",
    "textv": "caps",
    "glass": "soft",
    "shift": "bar",
    "peak": "on"
   },
   "lim": {
    "red": 6500,
    "divs": 8,
    "max": 7200
   },
   "cols": {
    "pattern": "#22FFFFFF"
   }
  },
  {
   "id": "speed",
   "type": "speed",
   "style": "dial",
   "region": "free",
   "weight": 1,
   "x": 0.52,
   "y": 0.04,
   "w": 0.46,
   "h": 0.7,
   "bare": true,
   "z": 0,
   "cluster": {
    "dialv": "step",
    "needle": "blade",
    "scale": "ticks",
    "glow": "strong",
    "startup": "sweep_fast",
    "ease": "snappy",
    "bg": "carbon",
    "texture": "none",
    "bezel": "none",
    "depth": "rich",
    "digv": "split",
    "textv": "caps",
    "glass": "soft",
    "shift": "off",
    "peak": "on"
   },
   "lim": {
    "max": 160,
    "divs": 8,
    "inv": true
   },
   "cols": {
    "pattern": "#22FFFFFF"
   }
  },
  {
   "id": "gear",
   "type": "gear",
   "region": "free",
   "weight": 1,
   "x": 0.455,
   "y": 0.52,
   "w": 0.09,
   "h": 0.24,
   "bare": true,
   "z": 2
  },
  {
   "id": "carplay",
   "type": "carplay",
   "region": "free",
   "weight": 1,
   "x": 0.28,
   "y": 0.78,
   "w": 0.2,
   "h": 0.2,
   "bare": false,
   "z": 0,
   "shape": "chevr",
   "cols": {
    "cardBorder": "#FFD400"
   }
  },
  {
   "id": "lamps",
   "type": "lamps",
   "region": "free",
   "weight": 1,
   "x": 0.02,
   "y": 0.8,
   "w": 0.24,
   "h": 0.16,
   "bare": true,
   "z": 0
  },
  {
   "id": "coolant",
   "type": "coolant",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.52,
   "y": 0.8,
   "w": 0.12,
   "h": 0.16,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "slant",
    "barmarks": "ticks",
    "bartrack": "filled",
    "digv": "split",
    "textv": "caps",
    "depth": "rich"
   }
  },
  {
   "id": "oil",
   "type": "oil",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.65,
   "y": 0.8,
   "w": 0.12,
   "h": 0.16,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "slant",
    "barmarks": "ticks",
    "bartrack": "filled",
    "digv": "split",
    "textv": "caps",
    "depth": "rich"
   }
  },
  {
   "id": "fuel",
   "type": "fuel",
   "style": "bar",
   "region": "free",
   "weight": 1,
   "x": 0.78,
   "y": 0.8,
   "w": 0.12,
   "h": 0.16,
   "bare": true,
   "z": 0,
   "cluster": {
    "barv": "slant",
    "barmarks": "ticks",
    "bartrack": "filled",
    "digv": "split",
    "textv": "caps",
    "depth": "rich"
   }
  }
 ]
}
)JSON" },
};
bool isBuiltinKey(const QString &key)
{
    for (const Builtin &b : kBuiltins)
        if (key == b.key)
            return true;
    return false;
}


QJsonObject readObject(const QString &path, bool *ok)
{
    *ok = false;
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly))
        return QJsonObject();
    const QJsonDocument d = QJsonDocument::fromJson(f.readAll());
    if (!d.isObject())
        return QJsonObject();
    *ok = true;
    return d.object();
}


// ---- geometry shared by the menu previews and the grid -> free conversion ----
// Everything is a fraction (0..1) of the stage (the screen under the header).
void splitRegion(QVariantList &out, const QVariantList &list, const QString &region,
                 double x, double y, double w, double h, bool vertical)
{
    double total = 0;
    for (const QVariant &v : list)
        total += v.toMap().value("weight", 1.0).toDouble();
    if (total <= 0)
        return;
    double pos = 0;
    for (const QVariant &v : list) {
        const QVariantMap m = v.toMap();
        const double f = m.value("weight", 1.0).toDouble() / total;
        QVariantMap o;
        o["id"] = m.value("id");
        o["type"] = m.value("type");
        o["style"] = m.value("style");
        o["region"] = region;
        o["shape"] = QString();
        o["bare"] = false;
        o["z"] = 0;
        if (vertical) {
            o["x"] = x; o["w"] = w;
            o["y"] = y + pos * h; o["h"] = f * h * 0.97;
        } else {
            o["y"] = y; o["h"] = h;
            o["x"] = x + pos * w; o["w"] = f * w * 0.97;
        }
        pos += f;
        out.append(o);
    }
}

QVariantList computeShapes(const QHash<QString, QVariantList> &regions, const QString &stage, double wing)
{
    QVariantList out;
    if (stage == QLatin1String("free")) {
        for (const QVariant &v : regions.value("free")) {
            const QVariantMap m = v.toMap();
            QVariantMap o;
            o["id"] = m.value("id"); o["type"] = m.value("type"); o["style"] = m.value("style");
            o["region"] = "free";
            o["x"] = m.value("x"); o["y"] = m.value("y"); o["w"] = m.value("w"); o["h"] = m.value("h");
            o["shape"] = m.value("shape").toString(); o["shapeadj"] = m.value("shapeadj"); o["bare"] = m.value("bare").toBool();
            o["z"] = m.value("z").toInt();
            o["clip"] = m.value("clip").toBool(); o["fade"] = m.value("fade").toDouble();
            o["palette"] = m.value("palette").toString(); o["cluster"] = m.value("cluster"); o["cols"] = m.value("cols"); o["lim"] = m.value("lim"); o["txt"] = m.value("txt"); o["demo"] = m.value("demo").toString(); o["align"] = m.value("align").toString(); o["tfit"] = m.contains("tfit") ? m.value("tfit").toBool() : true; o["wrap"] = m.value("wrap").toBool();
            o["fx"] = m.value("fx").toMap();
            out.append(o);
        }
        return out;
    }
    const QVariantList top = regions.value("top"), left = regions.value("left"),
                       right = regions.value("right"), bottom = regions.value("bottom");
    const double gx = 0.008, gy = 0.02;
    const double topH = top.isEmpty() ? 0.0 : 0.14;
    const double botH = bottom.isEmpty() ? 0.0 : 0.15;
    const double y0 = topH > 0 ? topH + gy : 0.0;
    const double y1 = botH > 0 ? 1.0 - botH - gy : 1.0;
    const double bh = y1 - y0;
    const double lw = left.isEmpty() ? 0.0 : wing;
    const double rw = right.isEmpty() ? 0.0 : wing;
    const double cx = lw > 0 ? lw + gx : 0.0;
    const double cw = (rw > 0 ? 1.0 - rw - gx : 1.0) - cx;
    splitRegion(out, top, "top", 0, 0, 1, topH, false);
    splitRegion(out, bottom, "bottom", 0, 1.0 - botH, 1, botH, false);
    splitRegion(out, left, "left", 0, y0, lw, bh, true);
    splitRegion(out, right, "right", 1.0 - rw, y0, rw, bh, true);
    QVariantMap vp;                                   // the centre viewport (CarPlay slot)
    vp["id"] = "viewport"; vp["type"] = "carplay"; vp["style"] = ""; vp["region"] = "viewport";
    vp["x"] = cx; vp["y"] = y0; vp["w"] = cw; vp["h"] = bh; vp["shape"] = QString(); vp["bare"] = false; vp["z"] = 0;
    out.append(vp);
    return out;
}

QString defaultStyle(const QString &type)
{
    if (type == "speed")
        return "digital";
    return "bar";
}
}

LayoutManager::LayoutManager(VehicleState *vehicle, Config *config, ThemeManager *theme, QObject *parent)
    : QObject(parent), m_v(vehicle), m_cfg(config), m_theme(theme)
{
    m_dir = m_cfg->dataDir() + "/layouts";
    QDir().mkpath(m_dir);
    seedDefaults();
    migrateFiles();
    refreshPresets();

    m_user = m_cfg->layoutPreset();
    if (!hasPreset(m_user)) {
        qWarning("Layout: preset '%s' not found, using the first one", qPrintable(m_user));
        m_user = fallbackKey();
    }
    apply(m_user);

    connect(&m_timer, &QTimer::timeout, this, &LayoutManager::poll);
    m_timer.start(100);
}

// Writes the three built-in presets if the file is missing, or still the
// empty Phase 3 placeholder ("widgets": []). A file with real widgets is never touched.
void LayoutManager::seedDefaults()
{
    for (const Builtin &b : kBuiltins) {
        const QString path = m_dir + "/" + b.key + ".json";
        bool ok = false;
        const QJsonObject o = readObject(path, &ok);
        const bool needs = !QFile::exists(path) || (ok && o.value("widgets").toArray().isEmpty());
        if (!needs)
            continue;
        QFile f(path);
        if (f.open(QIODevice::WriteOnly)) {
            f.write(b.json);
            qInfo("Layout: wrote default %s", qPrintable(path));
        } else {
            qWarning("Layout: cannot write %s (built-in copy will be used)", qPrintable(path));
        }
    }
}

// Each shipped layout is paired with the colour preset that suits it. Every other (custom) layout
// takes the colours the user is using now, i.e. their currently chosen theme.
static QString pairedPreset(const QString &key, const QString &userTheme)
{
    static const struct { const char *layout; const char *preset; } kPairs[] = {
        { "bmw_cluster", "ember" },             { "bmw_sport", "sport" },              { "bmw_eco", "tri_stripe" },
        { "gta6_vice", "gta6_vice" }, { "forza_horizon", "forza_horizon" }, { "nfs_heat", "nfs_heat" },
        { "audi_classic", "audi_red" },         { "audi_infotainment", "audi_red" },   { "audi_performance", "audi_red" },
        { "ferrari_rosso", "ferrari_giallo" },  { "lamborghini_corsa", "lambo_verde" }, { "lamborghini_strada", "lambo_verde" },
    };
    for (const auto &p : kPairs)
        if (key == p.layout)
            return QString::fromLatin1(p.preset);
    return userTheme.isEmpty() ? QStringLiteral("ember") : userTheme;
}

QJsonObject LayoutManager::migratedTheme(const QString &key)
{
    if (!m_theme)
        return QJsonObject();
    return m_theme->presetTheme(pairedPreset(key, m_cfg->theme()));
}

// One pass at start-up: every layout file without a "theme" block gets one. Only that block is
// added; the widgets are not touched.
void LayoutManager::migrateFiles()
{
    if (!m_theme)
        return;
    const QStringList files = QDir(m_dir).entryList(QStringList() << "*.json", QDir::Files, QDir::Name);
    for (const QString &fn : files) {
        const QString path = m_dir + "/" + fn;
        bool ok = false;
        QJsonObject o = readObject(path, &ok);
        if (!ok || o.value("theme").isObject() || o.value("widgets").toArray().isEmpty())
            continue;
        o.insert(QStringLiteral("theme"), migratedTheme(fn.left(fn.size() - 5)));
        QSaveFile f(path);
        if (f.open(QIODevice::WriteOnly)) {
            f.write(QJsonDocument(o).toJson());
            if (f.commit())
                qInfo("Layout: %s now carries its own colours (theme block added)", qPrintable(fn));
        }
    }
}

void LayoutManager::publishTheme()
{
    emit themeDataChanged(m_themeObj, m_activeName);
}

// Writes the active layout's "theme" block into its file without touching anything else in it.
bool LayoutManager::saveThemeBlock()
{
    const QString path = m_dir + "/" + m_activeKey + ".json";
    bool ok = false;
    QJsonObject o = readObject(path, &ok);
    if (!ok) {
        for (const Builtin &b : kBuiltins)
            if (m_activeKey == b.key) {
                o = QJsonDocument::fromJson(b.json).object();
                ok = true;
            }
        if (!ok)
            return false;
    }
    o.insert(QStringLiteral("theme"), m_themeObj);
    QSaveFile f(path);
    if (!f.open(QIODevice::WriteOnly))
        return false;
    f.write(QJsonDocument(o).toJson());
    return f.commit();
}

// A colour preset was picked (THEME button / old list): its colours (and graphics folder) are copied
// into the active theme and stored in the layout file.
void LayoutManager::onPresetPicked(const QString &key)
{
    if (!m_theme || key.isEmpty())
        return;
    const QJsonObject keep = m_themeObj;
    m_themeObj = m_theme->presetTheme(key);
    if (keep.contains("night_tint"))
        m_themeObj.insert("night_tint", keep.value("night_tint"));
    // S2: a colour set changes colours only; the theme's icon pack and its own night palette stay
    const QString pack = keep.value("look").toObject().value("icon_pack").toString();
    if (!pack.isEmpty()) {
        QJsonObject look = m_themeObj.value("look").toObject();
        look.insert("icon_pack", pack);
        m_themeObj.insert("look", look);
    }
    if (keep.contains("night_colours"))
        m_themeObj.insert("night_colours", keep.value("night_colours"));
    if (!m_editing)
        saveThemeBlock();
    qInfo("Theme: colours of '%s' copied into '%s'", qPrintable(key), qPrintable(m_activeName));
    publishTheme();
}

void LayoutManager::onColourEdited(const QJsonObject &block, const QString &presetKey)
{
    Q_UNUSED(presetKey);
    if (block.isEmpty())
        return;
    m_themeObj = block;
    if (!m_editing)
        saveThemeBlock();
    publishTheme();
}

void LayoutManager::refreshPresets()
{
    QStringList keys;
    for (const Builtin &b : kBuiltins)
        keys << b.key;
    const QStringList files = QDir(m_dir).entryList(QStringList() << "*.json", QDir::Files, QDir::Name);
    for (const QString &fn : files) {
        const QString key = fn.left(fn.size() - 5);
        if (!keys.contains(key))
            keys << key;
    }
    m_presets.clear();
    const QStringList hidden = m_cfg->hiddenLayouts();
    for (const QString &key : std::as_const(keys)) {
        if (hidden.contains(key))
            continue;
        bool ok = false;
        QJsonObject o = readObject(m_dir + "/" + key + ".json", &ok);
        if (!ok) {
            // file missing/unreadable: only built-ins can still be shown
            bool builtin = false;
            for (const Builtin &b : kBuiltins) {
                if (key == b.key) {
                    o = QJsonDocument::fromJson(b.json).object();
                    builtin = true;
                }
            }
            if (!builtin)
                continue;
        }
        QVariantMap m;
        m["key"] = key;
        m["name"] = o.value("name").toString(key);
        m_presets.append(m);
    }
    emit presetsChanged();
}

QString LayoutManager::fallbackKey() const
{
    return m_presets.isEmpty() ? QStringLiteral("bmw_cluster") : m_presets.first().toMap().value("key").toString();
}

int LayoutManager::hiddenCount() const { return m_cfg->hiddenLayouts().size(); }

void LayoutManager::restoreHidden()
{
    m_cfg->setHiddenLayouts(QStringList());
    refreshPresets();
    emit changed();
}

bool LayoutManager::hasPreset(const QString &key) const
{
    for (const QVariant &v : m_presets)
        if (v.toMap().value("key").toString() == key)
            return true;
    return false;
}

bool LayoutManager::apply(const QString &key)
{
    bool ok = false;
    QJsonObject o = readObject(m_dir + "/" + key + ".json", &ok);
    if (!ok || (o.value("widgets").toArray().isEmpty() && isBuiltinKey(key))) {
        ok = false;
        for (const Builtin &b : kBuiltins) {
            if (key == b.key) {
                o = QJsonDocument::fromJson(b.json).object();
                ok = true;
                qWarning("Layout: '%s' unreadable or empty, using the built-in copy", qPrintable(key));
            }
        }
        if (!ok) {
            qWarning("Layout: cannot load '%s'", qPrintable(key));
            return false;
        }
    }
    parse(o);
    clearHistory();
    m_activeKey = key;
    m_activeName = o.value("name").toString(key);
    m_themeObj = o.value("theme").toObject();
    if (m_themeObj.isEmpty())
        m_themeObj = migratedTheme(key);          // e.g. after "reset to default": the paired colours
    qInfo("Layout: showing '%s'", qPrintable(m_activeName));
    publishTheme();
    emit changed();
    return true;
}

void LayoutManager::parse(const QJsonObject &o)
{
    m_regions.clear();
    for (const QString &r : kRegions)
        m_regions[r] = QVariantList();
    m_wing = qBound(0.15, o.value("wing_fraction").toDouble(0.30), 0.45);
    m_stage = (o.value("stage").toString() == "free") ? "free" : "grid";
    m_car = o.value("car").toObject();                  // S3e: the car the theme was made for (may be empty)

    const QJsonArray arr = o.value("widgets").toArray();
    int n = 0;
    QSet<QString> usedIds;
    for (const QJsonValue &v : arr) {
        ++n;
        const QJsonObject w = v.toObject();
        const QString type = w.value("type").toString();
        if (!kTypes.contains(type)) {
            qWarning("Layout: widget %d has unknown type '%s' - skipped", n, qPrintable(type));
            continue;
        }
        QString region = w.value("region").toString("right");
        if (!kRegions.contains(region)) {
            qWarning("Layout: widget %d has unknown region '%s' - using 'right'", n, qPrintable(region));
            region = "right";
        }
        QString style = w.value("style").toString();
        if (!kStyles.contains(style))
            style = defaultStyle(type);

        QVariantMap m;
        QString id = w.value("id").toString(type + QString::number(n));
        while (usedIds.contains(id))
            id += "_" + QString::number(n);          // ids must be unique (edit mode uses them)
        usedIds.insert(id);
        m["id"] = id;
        m["type"] = type;
        m["style"] = style;
        m["region"] = region;
        m["weight"] = qBound(0.2, w.value("weight").toDouble(1.0), 10.0);
        if (region == "free") {
            // free placement: x, y, w, h are fractions (0..1) of the stage (the screen under the header)
            // S3: an item may hang over the screen edge (only the empty part of its box goes off-screen)
            m["x"] = qBound(-1.0, w.value("x").toDouble(0.0), 1.0);
            m["y"] = qBound(-1.0, w.value("y").toDouble(0.0), 1.0);
            m["w"] = qBound(0.04, w.value("w").toDouble(0.2), 1.0);
            m["h"] = qBound(0.04, w.value("h").toDouble(0.3), 1.0);
            m["bare"] = w.value("bare").toBool(true);       // true = no card behind it (OEM look)
            m["z"] = w.value("z").toInt(0);
            { const QString sh = w.value("shape").toString(); m["shape"] = kShapes.contains(sh) ? sh : QString(); }
            m["shapeadj"] = w.value("shapeadj").toObject().toVariantMap();     // the card shape's point: size, start, tip, end
            { const QString al = w.value("align").toString(); m["align"] = (al == "left" || al == "centre" || al == "right") ? al : QString(); }
            m["palette"] = w.value("palette").toString();                    // own colour preset for this widget ("" = the theme's)
            m["cluster"] = w.value("cluster").toObject().toVariantMap();     // this widget's own gauge design parts (empty = built-in look)
            m["txt"] = w.value("txt").toObject().toVariantMap();             // this widget's text settings (show/hide, size, nudge)
            m["lim"] = w.value("lim").toObject().toVariantMap();              // this gauge's own limits and marker
            m["cols"] = w.value("cols").toObject().toVariantMap();           // this widget's own single-colour overrides (role -> "#rrggbb")
            m["tfit"] = w.value("textfit").toBool(true);                     // info text stays inside the shape
            m["wrap"] = w.value("wrap").toBool(false);                       // info text may wrap onto more lines
            m["clip"] = w.value("clip").toBool(false);                       // content is cut to the shape
            m["fade"] = qBound(0.0, w.value("fade").toDouble(0.0), 1.0);     // soft edge inside the shape
            m["fx"] = w.value("fx").toObject().toVariantMap();               // S3: rotation, edge distances, card effect
        }
        QVariantList list = m_regions.value(region);
        list.append(m);
        m_regions[region] = list;
    }
}

void LayoutManager::select(const QString &key)
{
    if (m_editing)
        return;                              // finish or cancel editing first
    if (!hasPreset(key)) {
        qWarning("Layout: unknown preset '%s'", qPrintable(key));
        return;
    }
    m_user = key;
    m_cfg->setLayoutPreset(key);
    apply(key);
}

QStringList LayoutManager::builtinKeys()
{
    QStringList k;
    for (const Builtin &b : kBuiltins)
        k << QString::fromLatin1(b.key);
    return k;
}

QJsonObject LayoutManager::builtinLayout(const QString &key)
{
    for (const Builtin &b : kBuiltins)
        if (key == b.key)
            return QJsonDocument::fromJson(b.json).object();
    return QJsonObject();
}

// S1: the list of theme files changed on disk (USB import, Theme Studio preview)
void LayoutManager::rescan()
{
    refreshPresets();
    emit changed();
}

void LayoutManager::reloadAndSelect(const QString &key)
{
    refreshPresets();
    select(key);
}

// Sport flag (read-only PT-CAN 0x545) switches to the sport preset; when it
// clears, the user's own preset comes back.
void LayoutManager::poll()
{
    if (m_editing || m_styling)
        return;                              // no automatic switching while editing
    // which theme Sport wants ("" = the user's own): a menu preview wins, then the real Sport flag
    QString want;
    if (m_previewLayoutOn) {
        want = m_previewLayoutKey;
    } else {
        const bool flag = (m_v->sport() && !m_v->canStale()) || m_previewSport;
        if (flag && m_cfg->sportLayoutEnabled())
            want = m_cfg->sportLayoutPreset();
    }
    if (want == m_sportKeyApplied)
        return;
    m_sportKeyApplied = want;
    m_sport = !want.isEmpty();
    const QString target = m_sport ? want : m_user;
    qInfo("Layout: Sport %s", m_sport ? "on" : "off");
    if (!hasPreset(target) || !apply(target))
        emit changed();   // still update the SPORT tag
}

void LayoutManager::setSportPreview(bool on)
{
    m_previewSport = on;
    poll();
}

void LayoutManager::previewSportLayout(bool active, const QString &key)
{
    m_previewLayoutOn = active;
    m_previewLayoutKey = active ? key : QString();
    poll();
}

// ======================================================================
// Edit Layout mode
// ======================================================================
bool LayoutManager::isBuiltin() const
{
    for (const Builtin &b : kBuiltins)
        if (m_activeKey == b.key)
            return true;
    return false;
}

LayoutManager::Snap LayoutManager::snap() const
{
    Snap s;
    s.regions = m_regions;
    s.stage = m_stage;
    s.wing = m_wing;
    for (auto it = s.regions.begin(); it != s.regions.end(); ++it) {     // the play-now token is not part of the design
        QVariantList l = it.value();
        for (int i = 0; i < l.size(); ++i) {
            QVariantMap m = l.at(i).toMap();
            if (m.remove(QStringLiteral("demo")) > 0)
                l[i] = m;
        }
        it.value() = l;
    }
    return s;
}

// Called after a change with the state from before it. Identical state = no step; a quick run of edits to one item = one step.
void LayoutManager::recordUndo(const Snap &before, const QString &coalesceId)
{
    if (m_batch)
        return;
    const Snap now = snap();
    if (now.regions == before.regions && now.stage == before.stage)
        return;
    ++m_histVer;
    const bool join = !coalesceId.isEmpty() && coalesceId == m_undoId && m_undoClock.isValid() && m_undoClock.elapsed() < 1500;
    m_undoId = coalesceId;
    m_undoClock.restart();
    m_redo.clear();
    if (join)
        return;
    m_undo.append(before);
    while (m_undo.size() > 30)
        m_undo.removeFirst();
}

void LayoutManager::restoreSnap(const Snap &s)
{
    m_regions = s.regions;
    m_stage = s.stage;
    m_wing = s.wing;
    m_undoId.clear();
    m_dirty = true;
    if (m_editing) {
        emit changed();
        return;
    }
    if (!persistActive())
        emit changed();
}

void LayoutManager::histTrim(int n)
{
    while (m_undo.size() > n && !m_undo.isEmpty())
        m_undo.removeLast();
    m_redo.clear();
    emit changed();
}

void LayoutManager::beginBatch()
{
    m_batchSnap = snap();
    m_batch = true;
}

void LayoutManager::endBatch()
{
    if (!m_batch)
        return;
    m_batch = false;
    recordUndo(m_batchSnap);
}

void LayoutManager::undo()
{
    if (m_undo.isEmpty())
        return;
    ++m_histVer;
    m_redo.append(snap());
    restoreSnap(m_undo.takeLast());
}

void LayoutManager::redo()
{
    if (m_redo.isEmpty())
        return;
    ++m_histVer;
    m_undo.append(snap());
    restoreSnap(m_redo.takeLast());
}

void LayoutManager::revertToSaved()
{
    if (m_undo.isEmpty())
        return;
    const Snap first = m_undo.first();
    m_undo.clear();
    m_redo.clear();
    m_undo.append(snap());           // so Undo can bring the changes back
    restoreSnap(first);
}

void LayoutManager::touch()
{
    m_dirty = true;
    emit changed();
}

void LayoutManager::startEdit()
{
    if (m_editing)
        return;
    m_editing = true;
    m_dirty = false;
    qInfo("Layout: edit mode on ('%s')", qPrintable(m_activeName));
    emit editingChanged();
    emit changed();
}

void LayoutManager::cancelEdit()
{
    if (!m_editing)
        return;
    m_editing = false;
    m_dirty = false;
    apply(m_activeKey);                      // reload from the file: unsaved changes are dropped
    qInfo("Layout: edit cancelled");
    emit editingChanged();
}

bool LayoutManager::take(const QString &id, QString *region, int *index, QVariantMap *out)
{
    for (const QString &r : kRegions) {
        QVariantList list = m_regions.value(r);
        for (int i = 0; i < list.size(); ++i) {
            if (list.at(i).toMap().value("id").toString() == id) {
                *region = r;
                *index = i;
                *out = list.at(i).toMap();
                list.removeAt(i);
                m_regions[r] = list;
                return true;
            }
        }
    }
    return false;
}

bool LayoutManager::mutateWidget(const QString &id, const std::function<void(QVariantMap &)> &fn)
{
    for (const QString &r : kRegions) {
        QVariantList list = m_regions.value(r);
        for (int i = 0; i < list.size(); ++i) {
            QVariantMap m = list.at(i).toMap();
            if (m.value("id").toString() == id) {
                fn(m);
                list[i] = m;
                m_regions[r] = list;
                touch();
                return true;
            }
        }
    }
    return false;
}

void LayoutManager::cycleStyle(const QString &id)
{
    if (!m_editing)
        return;
    mutateWidget(id, [](QVariantMap &m) {
        if (!kGaugeTypes.contains(m.value("type").toString()))
            return;                          // clock / obc / lamps / roof have no style
        const int i = kStyles.indexOf(m.value("style").toString());
        m["style"] = kStyles.at((i + 1) % kStyles.size());
    });
}

void LayoutManager::resizeWidget(const QString &id, double delta)
{
    if (!m_editing)
        return;
    mutateWidget(id, [delta](QVariantMap &m) {
        if (m.value("region").toString() == "free") {
            // free widgets grow / shrink around their centre
            const double f = delta > 0 ? 1.12 : 1.0 / 1.12;
            const double cx = m.value("x").toDouble() + m.value("w").toDouble() / 2;
            const double cy = m.value("y").toDouble() + m.value("h").toDouble() / 2;
            const double nw = qBound(0.04, m.value("w").toDouble() * f, 1.0);
            const double nh = qBound(0.04, m.value("h").toDouble() * f, 1.0);
            m["w"] = nw; m["h"] = nh;
            m["x"] = qBound(0.0, cx - nw / 2, 1.0 - nw);
            m["y"] = qBound(0.0, cy - nh / 2, 1.0 - nh);
            return;
        }
        m["weight"] = qBound(0.5, m.value("weight").toDouble() + delta, 10.0);
    });
}

void LayoutManager::nudgeWidget(const QString &id, double dx, double dy)
{
    if (!m_editing)
        return;
    mutateWidget(id, [dx, dy](QVariantMap &m) {
        if (m.value("region").toString() != "free")
            return;
        m["x"] = qBound(0.0, m.value("x").toDouble() + dx, 1.0 - m.value("w").toDouble());
        m["y"] = qBound(0.0, m.value("y").toDouble() + dy, 1.0 - m.value("h").toDouble());
    });
}

void LayoutManager::toggleBare(const QString &id)
{
    if (!m_editing)
        return;
    mutateWidget(id, [](QVariantMap &m) {
        if (m.value("region").toString() == "free")
            m["bare"] = !m.value("bare").toBool();
    });
}

void LayoutManager::removeWidget(const QString &id)
{
    if (!m_editing)
        return;
    QString r;
    int i = 0;
    QVariantMap w;
    if (take(id, &r, &i, &w))
        touch();
}

QString LayoutManager::uniqueId(const QString &type)
{
    QSet<QString> used;
    for (const QString &r : kRegions)
        for (const QVariant &v : m_regions.value(r))
            used.insert(v.toMap().value("id").toString());
    QString id;
    do {
        id = type + "_" + QString::number(++m_addCounter);
    } while (used.contains(id));
    return id;
}

QString LayoutManager::setWidgetType(const QString &id, const QString &type)
{
    if (!m_editing || !kTypes.contains(type))
        return id;
    QString newId = id;
    mutateWidget(id, [&](QVariantMap &m) {
        const QString old = m.value("type").toString();
        if (old == type)
            return;                          // same widget picked again: nothing to do
        newId = uniqueId(type);
        m["id"] = newId;
        m["type"] = type;
        const bool toGauge = kGaugeTypes.contains(type);
        const bool wasGauge = kGaugeTypes.contains(old);
        if (!toGauge || !wasGauge)
            m["style"] = defaultStyle(type);          // gauge -> gauge keeps the chosen style
        if (toGauge != wasGauge)
            m["weight"] = toGauge ? 1.0 : 1.5;
    });
    return newId;
}

QString LayoutManager::addWidgetAt(const QString &type, const QString &region, const QString &afterId)
{
    if (!m_editing || !kTypes.contains(type) || !kRegions.contains(region))
        return QString();
    QVariantMap m;
    const QString id = uniqueId(type);
    m["id"] = id;
    m["type"] = type;
    m["style"] = defaultStyle(type);
    m["region"] = region;
    m["weight"] = kGaugeTypes.contains(type) ? 1.0 : 1.5;
    if (region == "free") {
        m["x"] = 0.4; m["y"] = 0.3; m["w"] = 0.2; m["h"] = 0.35; m["bare"] = true; m["z"] = 0;
    }
    QVariantList list = m_regions.value(region);
    int at = list.size();
    if (!afterId.isEmpty()) {
        for (int i = 0; i < list.size(); ++i)
            if (list.at(i).toMap().value("id").toString() == afterId)
                at = i + 1;
    }
    list.insert(at, m);
    m_regions[region] = list;
    touch();
    return id;
}

void LayoutManager::adjustWings(double delta)
{
    if (!m_editing)
        return;
    m_wing = qBound(0.15, m_wing + delta, 0.45);
    touch();
}

QJsonObject LayoutManager::toJson() const
{
    QJsonArray arr;
    for (const QString &r : kRegions) {
        for (const QVariant &v : m_regions.value(r)) {
            const QVariantMap m = v.toMap();
            QJsonObject j;
            j.insert(QStringLiteral("id"), m.value("id").toString());
            j.insert(QStringLiteral("type"), m.value("type").toString());
            j.insert(QStringLiteral("style"), m.value("style").toString());
            j.insert(QStringLiteral("region"), r);
            j.insert(QStringLiteral("weight"), m.value("weight").toDouble());
            if (r == QLatin1String("free")) {
                j.insert(QStringLiteral("x"), qRound(m.value("x").toDouble() * 1000) / 1000.0);
                j.insert(QStringLiteral("y"), qRound(m.value("y").toDouble() * 1000) / 1000.0);
                j.insert(QStringLiteral("w"), qRound(m.value("w").toDouble() * 1000) / 1000.0);
                j.insert(QStringLiteral("h"), qRound(m.value("h").toDouble() * 1000) / 1000.0);
                j.insert(QStringLiteral("bare"), m.value("bare").toBool());
                j.insert(QStringLiteral("z"), m.value("z").toInt());
                if (!m.value("shape").toString().isEmpty())
                    j.insert(QStringLiteral("shape"), m.value("shape").toString());
                if (!m.value("shapeadj").toMap().isEmpty())
                    j.insert(QStringLiteral("shapeadj"), QJsonObject::fromVariantMap(m.value("shapeadj").toMap()));
                if (m.value("clip").toBool())
                    j.insert(QStringLiteral("clip"), true);
                if (!m.value("align").toString().isEmpty())
                    j.insert(QStringLiteral("align"), m.value("align").toString());
                if (m.contains("tfit") && !m.value("tfit").toBool())
                    j.insert(QStringLiteral("textfit"), false);
                if (m.value("wrap").toBool())
                    j.insert(QStringLiteral("wrap"), true);
                if (!m.value("palette").toString().isEmpty())
                    j.insert(QStringLiteral("palette"), m.value("palette").toString());
                if (!m.value("cluster").toMap().isEmpty())
                    j.insert(QStringLiteral("cluster"), QJsonObject::fromVariantMap(m.value("cluster").toMap()));
                if (!m.value("lim").toMap().isEmpty())
                    j.insert(QStringLiteral("lim"), QJsonObject::fromVariantMap(m.value("lim").toMap()));
                if (!m.value("cols").toMap().isEmpty())
                    j.insert(QStringLiteral("cols"), QJsonObject::fromVariantMap(m.value("cols").toMap()));
                if (!m.value("txt").toMap().isEmpty())
                    j.insert(QStringLiteral("txt"), QJsonObject::fromVariantMap(m.value("txt").toMap()));
                if (m.value("fade").toDouble() > 0.001)
                    j.insert(QStringLiteral("fade"), qRound(m.value("fade").toDouble() * 100) / 100.0);
                if (!m.value("fx").toMap().isEmpty())
                    j.insert(QStringLiteral("fx"), QJsonObject::fromVariantMap(m.value("fx").toMap()));
            }
            arr.append(j);
        }
    }
    QJsonObject o;
    o.insert(QStringLiteral("name"), m_activeName);
    o.insert(QStringLiteral("version"), 1);
    o.insert(QStringLiteral("wing_fraction"), qRound(m_wing * 100) / 100.0);
    o.insert(QStringLiteral("stage"), m_stage);
    o.insert(QStringLiteral("widgets"), arr);
    if (!m_themeObj.isEmpty())
        o.insert(QStringLiteral("theme"), m_themeObj);
    if (!m_car.isEmpty())
        o.insert(QStringLiteral("car"), m_car);
    return o;
}

bool LayoutManager::saveFile(const QString &key)
{
    const QString path = m_dir + "/" + key + ".json";
    QSaveFile f(path);                       // atomic: never a half-written layout
    if (!f.open(QIODevice::WriteOnly)) {
        qWarning("Layout: cannot write %s", qPrintable(path));
        return false;
    }
    f.write(QJsonDocument(toJson()).toJson());
    if (!f.commit()) {
        qWarning("Layout: commit failed for %s", qPrintable(path));
        return false;
    }
    qInfo("Layout: saved %s", qPrintable(path));
    return true;
}

void LayoutManager::saveAndExit()
{
    if (!m_editing)
        return;
    if (!saveFile(m_activeKey))
        return;                              // stay in edit mode so nothing is lost
    m_editing = false;
    m_dirty = false;
    refreshPresets();
    emit editingChanged();
    emit changed();
}

void LayoutManager::saveAsNew()
{
    if (!m_editing)
        return;
    int n = 1;
    while (QFile::exists(m_dir + "/custom_" + QString::number(n) + ".json"))
        ++n;
    const QString key = "custom_" + QString::number(n);
    const QString oldName = m_activeName;
    m_activeName = "Custom " + QString::number(n);
    if (!saveFile(key)) {
        m_activeName = oldName;
        return;
    }
    m_activeKey = key;
    m_user = key;
    m_cfg->setLayoutPreset(key);
    m_editing = false;
    m_dirty = false;
    refreshPresets();
    emit editingChanged();
    emit changed();
}

void LayoutManager::resetToDefault()
{
    if (!m_editing || !isBuiltin())
        return;
    for (const Builtin &b : kBuiltins) {
        if (m_activeKey != b.key)
            continue;
        QFile f(m_dir + "/" + b.key + ".json");
        if (f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
            f.write(b.json);
            f.close();
        }
        m_dirty = false;
        apply(m_activeKey);                  // reload; stays in edit mode
        qInfo("Layout: '%s' reset to its default", b.key);
        return;
    }
}

void LayoutManager::deletePreset()
{
    if (!m_editing || isBuiltin())
        return;
    const QString key = m_activeKey;
    QFile::remove(m_dir + "/" + key + ".json");
    qInfo("Layout: deleted '%s'", qPrintable(key));
    m_editing = false;
    m_dirty = false;
    refreshPresets();
    m_user = fallbackKey();
    m_cfg->setLayoutPreset(m_user);
    apply(m_user);
    emit editingChanged();
}

// ======================================================================
// Side-menu support: previews and "place a widget anywhere"
// ======================================================================
QVariantList LayoutManager::currentShapes() const
{
    return computeShapes(m_regions, m_stage, m_wing);
}

QVariantList LayoutManager::layoutShapes(const QString &key) const
{
    if (key == m_activeKey)
        return currentShapes();
    bool ok = false;
    QJsonObject o = readObject(m_dir + "/" + key + ".json", &ok);
    if (!ok || (o.value("widgets").toArray().isEmpty() && isBuiltinKey(key))) {
        ok = false;
        for (const Builtin &b : kBuiltins)
            if (key == b.key) {
                o = QJsonDocument::fromJson(b.json).object();
                ok = true;
            }
        if (!ok)
            return QVariantList();
    }
    return shapesFromJson(o);
}

// S1: item rectangles (fractions of the stage) of any layout file, used by the theme package converter.
QVariantList LayoutManager::shapesFromJson(const QJsonObject &o)
{
    QHash<QString, QVariantList> regions;
    int n = 0;
    for (const QJsonValue &v : o.value("widgets").toArray()) {
        ++n;
        const QJsonObject w = v.toObject();
        const QString type = w.value("type").toString();
        if (!kTypes.contains(type))
            continue;
        QString region = w.value("region").toString("right");
        if (!kRegions.contains(region))
            region = "right";
        QVariantMap m;
        m["id"] = w.value("id").toString(type + QString::number(n));
        m["type"] = type;
        m["style"] = w.value("style").toString();
        m["weight"] = qBound(0.2, w.value("weight").toDouble(1.0), 10.0);
        m["x"] = w.value("x").toDouble(0.0); m["y"] = w.value("y").toDouble(0.0);
        m["w"] = w.value("w").toDouble(0.2); m["h"] = w.value("h").toDouble(0.3);
        m["bare"] = w.value("bare").toBool(true);
        m["z"] = w.value("z").toInt(0);
        const QString sh = w.value("shape").toString();
        m["shape"] = kShapes.contains(sh) ? sh : QString();
        QVariantList list = regions.value(region);
        list.append(m);
        regions[region] = list;
    }
    const QString stage = (o.value("stage").toString() == "free") ? "free" : "grid";
    return computeShapes(regions, stage, qBound(0.15, o.value("wing_fraction").toDouble(0.30), 0.45));
}

// Turns a grid layout into a free one (same positions) so anything can be placed anywhere.
void LayoutManager::convertToFree()
{
    if (m_stage == QLatin1String("free"))
        return;
    const QVariantList shapes = computeShapes(m_regions, m_stage, m_wing);
    QVariantList freeList;
    for (const QVariant &v : shapes) {
        QVariantMap m = v.toMap();
        if (m.value("id").toString() == QLatin1String("viewport"))
            m["id"] = uniqueId("carplay");
        m["region"] = "free";
        m["weight"] = 1.0;
        if (m.value("style").toString().isEmpty())
            m["style"] = defaultStyle(m.value("type").toString());
        freeList.append(m);
    }
    for (const QString &r : kRegions)
        m_regions[r] = QVariantList();
    m_regions["free"] = freeList;
    m_stage = "free";
}

bool LayoutManager::persistActive()
{
    if (isBuiltin()) {
        int n = 1;
        while (QFile::exists(m_dir + "/custom_" + QString::number(n) + ".json"))
            ++n;
        const QString key = "custom_" + QString::number(n);
        const QString oldName = m_activeName;
        m_activeName = "Custom " + QString::number(n);
        if (!saveFile(key)) {
            m_activeName = oldName;
            return false;
        }
        m_activeKey = key;
        m_user = key;
        m_cfg->setLayoutPreset(key);
    } else if (!saveFile(m_activeKey)) {
        return false;
    }
    m_dirty = false;
    refreshPresets();
    emit changed();
    return true;
}

// Puts a widget at x,y,w,h (fractions of the stage). Single-instance widgets (Z4, CarPlay,
// lamps, roof, clock, trip info) are MOVED if they already exist. A built-in layout is never
// overwritten: the result is saved as a new "Custom N" layout.

// Auto-align: pulls a rectangle (fractions of the screen) so its edges line up with the screen
// edges and with the edges of tiles next to it, leaving one even small gap between neighbours.
static void snapRect(const QVariantList &list, const QString &selfId, double &x, double &y,
                     double &w, double &h)
{
    const double tol = 0.03, gap = 0.008;
    auto pull = [&](bool horiz) {
        double &pos = horiz ? x : y;
        const double len = horiz ? w : h;
        double best = tol, delta = 0;
        auto tryEdge = [&](double edge, double target) {      // move `edge` onto `target`
            const double d = target - edge;
            if (qAbs(d) < best) { best = qAbs(d); delta = d; }
        };
        tryEdge(pos, 0.0);
        tryEdge(pos + len, 1.0);
        for (const QVariant &v : list) {
            const QVariantMap o = v.toMap();
            if (o.value("id").toString() == selfId)
                continue;
            const double ox = o.value("x").toDouble(), oy = o.value("y").toDouble();
            const double ow = o.value("w").toDouble(), oh = o.value("h").toDouble();
            // only tiles that overlap in the other direction count as neighbours
            const bool near = horiz ? (y < oy + oh + tol && y + h > oy - tol)
                                    : (x < ox + ow + tol && x + w > ox - tol);
            if (!near)
                continue;
            const double o0 = horiz ? ox : oy, o1 = o0 + (horiz ? ow : oh);
            tryEdge(pos, o1 + gap);                 // I sit after it
            tryEdge(pos + len, o0 - gap);           // I sit before it
            tryEdge(pos, o0);                       // same start edge
            tryEdge(pos + len, o1);                 // same end edge
        }
        pos = qBound(0.0, pos + delta, 1.0 - len);
    };
    pull(true);
    pull(false);
}

QString LayoutManager::placeWidget(const QString &type, double x, double y, double w, double h,
                                   const QString &shape, bool bare, const QString &style,
                                   bool clip, double fade)
{
    if (!kTypes.contains(type))
        return QString();
    w = qBound(0.06, w, 1.0);
    h = qBound(0.06, h, 1.0);
    x = qBound(0.0, x, 1.0 - w);
    y = qBound(0.0, y, 1.0 - h);

    const Snap before = snap();
    convertToFree();
    if (m_snap)
        snapRect(m_regions.value("free"), QString(), x, y, w, h);
    static const QStringList single{"zcar", "carplay", "roof", "clock", "obc", "volume", "gforce", "laptimer", "gear", "camera"};
    QVariantList list = m_regions.value("free");
    int top = 0;
    for (int i = list.size() - 1; i >= 0; --i) {
        const QVariantMap m = list.at(i).toMap();
        if (single.contains(type) && m.value("type").toString() == type)
            list.removeAt(i);
        else
            top = qMax(top, m.value("z").toInt());
    }
    QVariantMap m;
    const QString id = uniqueId(type);
    m["id"] = id;
    m["type"] = type;
    if (kGaugeTypes.contains(type) && kStyles.contains(style))
        m["style"] = style;                                        // dial | bar | digital | text
    else
        m["style"] = (type == "rpm" || type == "speed") ? QString("dial") : defaultStyle(type);
    m["region"] = "free";
    m["weight"] = 1.0;
    m["x"] = x; m["y"] = y; m["w"] = w; m["h"] = h;
    m["bare"] = bare;
    m["z"] = top + 1;
    m["shape"] = kShapes.contains(shape) ? shape : QString();
    m["clip"] = clip;
    m["tfit"] = true;
    m["fade"] = qBound(0.0, fade, 1.0);
    list.append(m);
    m_regions["free"] = list;
    recordUndo(before);
    if (m_editing) {
        touch();
        return id;
    }
    m_dirty = true;
    if (!persistActive())
        emit changed();
    return id;
}

// "Create style": a new, completely empty free-stage layout that becomes the active one.
void LayoutManager::createBlank()
{
    if (m_editing)
        return;
    int n = 1;
    while (QFile::exists(m_dir + "/custom_" + QString::number(n) + ".json"))
        ++n;
    const QString key = "custom_" + QString::number(n);
    const QString oldName = m_activeName;
    const QString oldStage = m_stage;
    m_activeName = "New style " + QString::number(n);
    m_stage = "free";
    const QHash<QString, QVariantList> oldRegions = m_regions;
    for (const QString &r : kRegions)
        m_regions[r] = QVariantList();
    if (!saveFile(key)) {
        m_activeName = oldName;
        m_stage = oldStage;
        m_regions = oldRegions;
        return;
    }
    m_activeKey = key;
    m_user = key;
    m_cfg->setLayoutPreset(key);
    m_dirty = false;
    refreshPresets();
    emit changed();
}

// Changes a widget that is already on the screen (style, shape, card, clip, fade, position).
void LayoutManager::updateWidget(const QString &id, const QVariantMap &p)
{
    const Snap before = snap();
    convertToFree();
    QVariantMap pp = p;
    if (pp.contains("x") && pp.contains("y") && pp.contains("w") && pp.contains("h")) {
        double x = pp.value("x").toDouble(), y = pp.value("y").toDouble();
        double w = qBound(0.06, pp.value("w").toDouble(), 1.0), h = qBound(0.06, pp.value("h").toDouble(), 1.0);
        // S3: the box may hang over the edge (the Studio keeps what is drawn on the screen); at least 2 % stays on
        x = qBound(0.02 - w, x, 0.98); y = qBound(0.02 - h, y, 0.98);
        if (m_snap)
            snapRect(m_regions.value("free"), id, x, y, w, h);
        pp["x"] = x; pp["y"] = y; pp["w"] = w; pp["h"] = h;
    }
    const bool ok = mutateWidget(id, [&pp](QVariantMap &m) {
        const QVariantMap &p = pp;
        const QString type = m.value("type").toString();
        if (p.contains("style")) {
            const QString st = p.value("style").toString();
            if (kGaugeTypes.contains(type) && kStyles.contains(st))
                m["style"] = st;
        }
        if (p.contains("shape")) {
            const QString sh = p.value("shape").toString();
            m["shape"] = kShapes.contains(sh) ? sh : QString();
        }
        if (p.contains("bare"))
            m["bare"] = p.value("bare").toBool();
        if (p.contains("clip"))
            m["clip"] = p.value("clip").toBool();
        if (p.contains("align")) {
            const QString al = p.value("align").toString();
            m["align"] = (al == "left" || al == "centre" || al == "right") ? al : QString();
        }
        if (p.contains("palette"))
            m["palette"] = p.value("palette").toString();
        if (p.contains("cluster"))
            m["cluster"] = p.value("cluster").toMap();
        if (p.contains("txt"))
            m["txt"] = p.value("txt").toMap();
        if (p.contains("lim"))
            m["lim"] = p.value("lim").toMap();
        if (p.contains("cols"))
            m["cols"] = p.value("cols").toMap();
        if (p.contains("demo"))
            m["demo"] = p.value("demo").toString();      // "n:run" / "n:sweep": play-now token for the gauge preview, never saved
        if (p.contains("tfit"))
            m["tfit"] = p.value("tfit").toBool();
        if (p.contains("wrap"))
            m["wrap"] = p.value("wrap").toBool();
        if (p.contains("fade"))
            m["fade"] = qBound(0.0, p.value("fade").toDouble(), 1.0);
        if (p.contains("shapeadj"))
            m["shapeadj"] = p.value("shapeadj").toMap();
        if (p.contains("fx"))
            m["fx"] = p.value("fx").toMap();
        if (p.contains("x") && p.contains("y") && p.contains("w") && p.contains("h")) {
            const double w = qBound(0.06, p.value("w").toDouble(), 1.0);
            const double h = qBound(0.06, p.value("h").toDouble(), 1.0);
            m["w"] = w; m["h"] = h;
            m["x"] = qBound(0.02 - w, p.value("x").toDouble(), 0.98);
            m["y"] = qBound(0.02 - h, p.value("y").toDouble(), 0.98);
        }
    });
    if (ok)
        recordUndo(before, id);
    if (!ok || m_editing)
        return;
    m_dirty = true;
    if (!persistActive())
        emit changed();
}

// Moves a widget one layer forward (dir > 0) or back (dir < 0). Layers are renumbered 0..n-1 so the order is always clean,
// whatever order the widgets were placed in. Saved straight away.
void LayoutManager::moveLayer(const QString &id, int dir)
{
    const Snap before = snap();
    convertToFree();
    QVariantList list = m_regions.value("free");
    QList<int> order;
    for (int i = 0; i < list.size(); ++i)
        order.append(i);
    std::stable_sort(order.begin(), order.end(), [&list](int a, int b) {
        return list.at(a).toMap().value("z").toInt() < list.at(b).toMap().value("z").toInt();
    });
    int pos = -1;
    for (int k = 0; k < order.size(); ++k)
        if (list.at(order.at(k)).toMap().value("id").toString() == id)
            pos = k;
    if (pos < 0)
        return;
    const int to = pos + (dir > 0 ? 1 : -1);
    if (to < 0 || to >= order.size())
        return;
    std::swap(order[pos], order[to]);
    for (int k = 0; k < order.size(); ++k) {
        QVariantMap m = list.at(order.at(k)).toMap();
        m["z"] = k;
        list[order.at(k)] = m;
    }
    m_regions["free"] = list;
    recordUndo(before);
    touch();
    if (m_editing)
        return;
    m_dirty = true;
    if (!persistActive())
        emit changed();
}

// Removes a widget from the screen (saved straight away, like placing one).
void LayoutManager::removePlaced(const QString &id)
{
    const Snap before = snap();
    convertToFree();
    QString r;
    int i = 0;
    QVariantMap w;
    if (!take(id, &r, &i, &w))
        return;
    recordUndo(before);
    m_dirty = true;
    if (m_editing) {
        touch();
        return;
    }
    if (!persistActive())
        emit changed();
}

// ---- Style editor session: stays open until the style is named + saved (or discarded) ----
void LayoutManager::beginStyle(bool blank)
{
    if (m_editing || m_styling)
        return;
    m_sessKey = m_activeKey;
    m_sessBackup.clear();
    clearHistory();
    if (blank) {
        createBlank();
        if (m_activeKey == m_sessKey)
            return;                          // could not create the new style
    } else if (!isBuiltin()) {
        QFile f(m_dir + "/" + m_activeKey + ".json");
        if (f.open(QIODevice::ReadOnly))
            m_sessBackup = f.readAll();      // so Discard can put it back
    }
    m_styling = true;
    qInfo("Layout: style editor opened ('%s')", qPrintable(m_activeName));
    emit stylingChanged();
}

void LayoutManager::finishStyle(const QString &name)
{
    if (!m_styling)
        return;
    QString n = name.simplified().left(32);
    if (!isBuiltin()) {
        if (!n.isEmpty())
            m_activeName = n;
        saveFile(m_activeKey);
    }
    m_styling = false;
    m_sessBackup.clear();
    clearHistory();
    m_dirty = false;
    refreshPresets();
    emit stylingChanged();
    emit changed();
}

void LayoutManager::cancelStyle()
{
    if (!m_styling)
        return;
    const QString cur = m_activeKey;
    m_styling = false;
    if (cur != m_sessKey) {                  // a new style (or a copy of a built-in) was made: remove it
        if (!isBuiltinKey(cur))
            QFile::remove(m_dir + "/" + cur + ".json");
        refreshPresets();
        const QString back = hasPreset(m_sessKey) ? m_sessKey : fallbackKey();
        m_user = back;
        m_cfg->setLayoutPreset(back);
        apply(back);
    } else if (!m_sessBackup.isEmpty()) {    // an existing custom style: restore how it was
        QSaveFile f(m_dir + "/" + cur + ".json");
        if (f.open(QIODevice::WriteOnly)) {
            f.write(m_sessBackup);
            f.commit();
        }
        refreshPresets();
        apply(cur);
    }
    m_sessBackup.clear();
    clearHistory();
    m_dirty = false;
    qInfo("Layout: style editor discarded");
    emit stylingChanged();
    emit changed();
}

// Removes a theme from the list. Your own themes are deleted; the built-in ones are hidden (Library -> "Bring back deleted themes" restores them).
// The last theme is never removed.
void LayoutManager::deleteLayout(const QString &key)
{
    if (m_editing || !hasPreset(key) || m_presets.size() <= 1)
        return;
    if (isBuiltinKey(key)) {
        QStringList h = m_cfg->hiddenLayouts();
        if (!h.contains(key))
            h << key;
        m_cfg->setHiddenLayouts(h);
    } else {
        QFile::remove(m_dir + "/" + key + ".json");
    }
    qInfo("Layout: removed '%s'", qPrintable(key));
    refreshPresets();
    if (m_user == key) {
        m_user = fallbackKey();
        m_cfg->setLayoutPreset(m_user);
    }
    if (m_activeKey == key)
        apply(m_user);
    else
        emit changed();
}

// Renames one of your own themes (built-in names stay as they are).
void LayoutManager::renameLayout(const QString &key, const QString &name)
{
    const QString n = name.simplified().left(32);
    if (m_editing || n.isEmpty() || isBuiltinKey(key) || !hasPreset(key))
        return;
    bool ok = false;
    QJsonObject o = readObject(m_dir + "/" + key + ".json", &ok);
    if (!ok)
        return;
    o["name"] = n;
    QSaveFile f(m_dir + "/" + key + ".json");
    if (!f.open(QIODevice::WriteOnly))
        return;
    f.write(QJsonDocument(o).toJson(QJsonDocument::Indented));
    if (!f.commit())
        return;
    if (m_activeKey == key)
        m_activeName = n;
    refreshPresets();
    emit changed();
}

void LayoutManager::previewPreset(const QString &key)
{
    if (!m_theme || key.isEmpty())
        return;
    if (m_previewBackup.isEmpty())
        m_previewBackup = m_themeObj;
    m_themeObj = m_theme->presetTheme(key);
    publishTheme();
}

void LayoutManager::endPreview()
{
    if (m_previewBackup.isEmpty())
        return;
    m_themeObj = m_previewBackup;
    m_previewBackup = QJsonObject();
    publishTheme();
}

void LayoutManager::saveStyleAsNew(const QString &name)
{
    if (!m_styling)
        return;
    // a style that already existed is copied; a freshly made one just gets the name
    if (m_activeKey == m_sessKey && !isBuiltin()) {
        int n = 1;
        while (QFile::exists(m_dir + "/custom_" + QString::number(n) + ".json"))
            ++n;
        const QString key = "custom_" + QString::number(n);
        const QString oldName = m_activeName;
        m_activeName = "Custom " + QString::number(n);
        if (!saveFile(key)) {
            m_activeName = oldName;
            return;
        }
        QFile orig(m_dir + "/" + m_sessKey + ".json");
        if (!m_sessBackup.isEmpty() && orig.open(QIODevice::WriteOnly))
            orig.write(m_sessBackup);
        m_activeKey = key;
        m_user = key;
        m_cfg->setLayoutPreset(key);
    }
    finishStyle(name);
}

void LayoutManager::overwriteStyle(const QString &target)
{
    if (!m_styling || isBuiltinKey(target) || !hasPreset(target))
        return;
    bool ok = false;
    const QString targetName = readObject(m_dir + "/" + target + ".json", &ok).value("name").toString();
    const QString old = m_activeKey;
    const QString oldName = m_activeName;
    if (ok && !targetName.isEmpty())
        m_activeName = targetName;
    if (!saveFile(target)) {
        m_activeName = oldName;
        return;
    }
    if (old != target && !isBuiltinKey(old)) {
        if (old != m_sessKey) {
            QFile::remove(m_dir + "/" + old + ".json");      // temporary copy made by the editor
        } else if (!m_sessBackup.isEmpty()) {
            QFile orig(m_dir + "/" + old + ".json");
            if (orig.open(QIODevice::WriteOnly))
                orig.write(m_sessBackup);
        }
    }
    m_activeKey = target;
    m_user = target;
    m_cfg->setLayoutPreset(target);
    finishStyle(QString());
}
