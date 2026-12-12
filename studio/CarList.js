.pragma library
// S3e: the car pick list in File > Car > Add a car: Brand > Model > Engine.
// Picking an engine fills the car's name, engine code and redline, and works out its gauge ranges
// (rev counter from the redline, speedometer from the model's speed class, normal temperature, fuel and
// battery ranges). Every box stays editable, and anything missing can be typed in ("Not listed").
// The redlines are typical figures for each engine, not checked against each car: the Studio says so.
//
// Each model: [name, years, speedo top in mph, [[engine label, engine code, redline rpm, "p" petrol | "d" diesel], ...]]

var brands = [
  { n: "BMW", m: [
    ["1 Series (E87)", "2004-2011", 160, [["116i", "N45B16", 6500, "p"], ["118i", "N46B20", 6500, "p"], ["120i", "N46B20", 6500, "p"], ["130i", "N52B30", 7000, "p"], ["118d", "N47D20", 4500, "d"], ["120d", "N47D20", 4500, "d"]]],
    ["1 Series (F20)", "2011-2019", 160, [["118i", "B38B15", 6500, "p"], ["120d", "B47D20", 4800, "d"], ["M135i", "N55B30", 7000, "p"], ["M140i", "B58B30", 7000, "p"]]],
    ["2 Series (F22/F23)", "2014-2021", 160, [["218i", "B38B15", 6500, "p"], ["220i", "B48B20", 6500, "p"], ["230i", "B48B20", 6500, "p"], ["M235i", "N55B30", 7000, "p"], ["M240i", "B58B30", 7000, "p"], ["218d", "B47D20", 4800, "d"], ["220d", "B47D20", 4800, "d"]]],
    ["M2 (F87)", "2016-2021", 180, [["M2", "N55B30T0", 7000, "p"], ["M2 Competition / CS", "S55B30", 7600, "p"]]],
    ["2 Series (G42)", "2021-", 160, [["220i", "B48B20", 6500, "p"], ["M240i", "B58B30", 7000, "p"], ["220d", "B47D20", 4800, "d"]]],
    ["M2 (G87)", "2023-", 180, [["M2", "S58B30", 7200, "p"]]],
    ["3 Series (E30)", "1982-1994", 140, [["316i", "M40B16", 6200, "p"], ["318i", "M40B18", 6200, "p"], ["318is", "M42B18", 7000, "p"], ["320i", "M20B20", 6500, "p"], ["325i", "M20B25", 6500, "p"], ["M3", "S14B23", 7250, "p"]]],
    ["3 Series (E36)", "1990-2000", 160, [["316i", "M43B16", 6200, "p"], ["318i", "M43B18", 6200, "p"], ["318is", "M44B19", 6500, "p"], ["320i", "M52B20", 6500, "p"], ["323i", "M52B25", 6500, "p"], ["328i", "M52B28", 6500, "p"], ["M3 3.2", "S50B32", 7600, "p"], ["318tds", "M41D17", 4600, "d"]]],
    ["3 Series (E46)", "1998-2006", 160, [["316i", "N42B18", 6500, "p"], ["318i", "N46B20", 6500, "p"], ["320i", "M54B22", 6500, "p"], ["325i", "M54B25", 6500, "p"], ["330i", "M54B30", 6500, "p"], ["M3", "S54B32", 8000, "p"], ["320d", "M47D20", 4500, "d"], ["330d", "M57D30", 4600, "d"]]],
    ["3 Series (E90)", "2005-2012", 160, [["318i", "N46B20", 6500, "p"], ["320i", "N46B20", 6500, "p"], ["325i", "N52B25", 7000, "p"], ["330i", "N52B30", 7000, "p"], ["335i", "N54B30", 7000, "p"], ["M3", "S65B40", 8400, "p"], ["320d", "N47D20", 4800, "d"], ["330d", "M57D30", 4800, "d"]]],
    ["3 Series (F30)", "2012-2019", 160, [["320i", "N20B20", 6500, "p"], ["330i", "B48B20", 6500, "p"], ["340i", "B58B30", 7000, "p"], ["320d", "B47D20", 5000, "d"], ["330d", "N57D30", 5000, "d"], ["M3 (F80)", "S55B30", 7300, "p"]]],
    ["5 Series (E39)", "1995-2003", 160, [["520i", "M52B20", 6500, "p"], ["525i", "M54B25", 6500, "p"], ["530i", "M54B30", 6500, "p"], ["540i", "M62B44", 6000, "p"], ["M5", "S62B50", 7000, "p"], ["530d", "M57D30", 4600, "d"]]],
    ["5 Series (E60)", "2003-2010", 160, [["525i", "N52B25", 7000, "p"], ["530i", "N52B30", 7000, "p"], ["535d", "M57D30", 4800, "d"], ["M5", "S85B50", 8250, "p"]]],
    ["Z3", "1995-2002", 160, [["1.8", "M43B18", 6200, "p"], ["1.9", "M44B19", 6500, "p"], ["2.0", "M52B20", 6500, "p"], ["2.2i", "M54B22", 6500, "p"], ["2.8", "M52B28", 6500, "p"], ["3.0i", "M54B30", 6500, "p"], ["M Roadster 3.2", "S50B32", 7600, "p"], ["M Roadster (S54)", "S54B32", 8000, "p"]]],
    ["Z4 (E85/E86)", "2003-2008", 160, [["2.0i", "N46B20", 6500, "p"], ["2.2i", "M54B22", 6500, "p"], ["2.5i", "M54B25", 6500, "p"], ["3.0i", "M54B30", 6500, "p"], ["2.5si", "N52B25", 7000, "p"], ["3.0si", "N52B30", 7000, "p"], ["Z4 M", "S54B32", 8000, "p"]]],
    ["Z4 (E89)", "2009-2016", 160, [["sDrive20i", "N20B20", 6500, "p"], ["sDrive23i", "N52B25", 7000, "p"], ["sDrive35i", "N54B30", 7000, "p"]]],
    ["Z4 (G29)", "2019-", 160, [["sDrive20i", "B48B20", 6500, "p"], ["M40i", "B58B30", 7000, "p"]]]
  ]},
  { n: "Volkswagen", m: [
    ["Golf Mk2", "1983-1992", 140, [["1.6", "EZ", 6000, "p"], ["GTI 8v", "PB", 6300, "p"], ["GTI 16v", "KR", 7000, "p"], ["1.6 diesel", "JP", 5000, "d"]]],
    ["Golf Mk4", "1997-2004", 140, [["1.4", "AHW", 6200, "p"], ["1.6", "AKL", 6200, "p"], ["GTI 1.8T", "AGU", 6500, "p"], ["V5 2.3", "AGZ", 6500, "p"], ["R32", "BFH", 6500, "p"], ["1.9 TDI", "ASZ", 4500, "d"]]],
    ["Golf Mk5", "2004-2009", 160, [["1.4 TSI", "BMY", 6500, "p"], ["GTI", "BWA", 6500, "p"], ["R32", "BUB", 6500, "p"], ["2.0 TDI", "BKD", 4500, "d"]]],
    ["Golf Mk7", "2012-2020", 160, [["1.0 TSI", "CHZ", 6000, "p"], ["1.4 TSI", "CZDA", 6000, "p"], ["GTI", "CHHB", 6500, "p"], ["Golf R", "CJXC", 6500, "p"], ["2.0 TDI", "CRBC", 4500, "d"]]],
    ["Polo Mk4", "2002-2009", 140, [["1.2", "BME", 6000, "p"], ["1.4", "BBY", 6000, "p"], ["GTI 1.8T", "BJX", 6500, "p"], ["1.9 TDI", "ATD", 4500, "d"]]],
    ["Passat (B5)", "1996-2005", 140, [["1.8T", "AWT", 6500, "p"], ["1.9 TDI", "AWX", 4500, "d"]]],
    ["Scirocco Mk3", "2008-2017", 160, [["1.4 TSI", "CAVD", 6500, "p"], ["2.0 TSI", "CCZB", 6500, "p"], ["R", "CDLA", 6500, "p"], ["2.0 TDI", "CBDB", 4500, "d"]]]
  ]},
  { n: "Audi", m: [
    ["A3 (8L)", "1996-2003", 140, [["1.8T", "AUM", 6500, "p"], ["S3", "APY", 6800, "p"], ["1.9 TDI", "ASZ", 4500, "d"]]],
    ["A3 (8P)", "2003-2012", 160, [["2.0 TFSI", "BWA", 6500, "p"], ["S3", "BHZ", 6800, "p"], ["2.0 TDI", "BKD", 4500, "d"]]],
    ["A4 (B6/B7)", "2000-2008", 160, [["1.8T", "BFB", 6500, "p"], ["2.0 TFSI", "BGB", 6500, "p"], ["S4 4.2", "BBK", 7000, "p"], ["2.0 TDI", "BLB", 4500, "d"]]],
    ["TT (8N)", "1998-2006", 160, [["1.8T", "APX", 6800, "p"], ["3.2 V6", "BHE", 6500, "p"]]],
    ["TT (8J)", "2006-2014", 160, [["2.0 TFSI", "CCTA", 6500, "p"], ["TTS", "CDMA", 6800, "p"], ["TT RS", "CEPA", 7000, "p"]]]
  ]},
  { n: "Mercedes-Benz", m: [
    ["C-Class (W203)", "2000-2007", 160, [["C180 Kompressor", "M271", 6500, "p"], ["C200 Kompressor", "M271", 6500, "p"], ["C220 CDI", "OM646", 4600, "d"]]],
    ["C-Class (W204)", "2007-2014", 160, [["C200", "M271", 6500, "p"], ["C220 CDI", "OM651", 4600, "d"], ["C63 AMG", "M156", 7200, "p"]]],
    ["SLK (R170)", "1996-2004", 160, [["200 Kompressor", "M111", 6500, "p"], ["230 Kompressor", "M111", 6500, "p"], ["SLK32 AMG", "M112", 6200, "p"]]],
    ["SLK (R171)", "2004-2011", 160, [["200 Kompressor", "M271", 6500, "p"], ["350", "M272", 6800, "p"], ["SLK55 AMG", "M113", 7000, "p"]]]
  ]},
  { n: "Ford", m: [
    ["Fiesta Mk6", "2002-2008", 140, [["1.4", "FXJA", 6300, "p"], ["ST", "Duratec 2.0", 6500, "p"], ["1.4 TDCi", "F6JA", 4500, "d"]]],
    ["Fiesta Mk7", "2008-2017", 140, [["1.0 EcoBoost", "M1JA", 6300, "p"], ["ST", "1.6 EcoBoost", 6500, "p"]]],
    ["Fiesta Mk8", "2017-2023", 160, [["1.0 EcoBoost", "B7JA", 6300, "p"], ["ST", "1.5 EcoBoost", 6500, "p"]]],
    ["Focus Mk1", "1998-2005", 140, [["1.6", "Zetec-SE", 6500, "p"], ["ST170", "Duratec ST", 7200, "p"], ["RS", "Duratec RS", 6500, "p"], ["1.8 TDCi", "F9DA", 4500, "d"]]],
    ["Focus Mk2", "2004-2011", 160, [["1.6", "Duratec", 6500, "p"], ["ST", "Duratec ST 2.5", 6500, "p"], ["RS", "Duratec RS 2.5", 6500, "p"], ["1.6 TDCi", "G8DA", 4500, "d"]]],
    ["Focus Mk3", "2011-2018", 160, [["1.0 EcoBoost", "M1DA", 6300, "p"], ["ST", "2.0 EcoBoost", 6500, "p"], ["RS", "2.3 EcoBoost", 6900, "p"]]],
    ["Puma (coupe)", "1997-2002", 140, [["1.4", "Zetec-SE", 6500, "p"], ["1.7", "Zetec-SE VCT", 7000, "p"]]],
    ["Mustang (S550)", "2015-2023", 180, [["2.3 EcoBoost", "2.3 EcoBoost", 6500, "p"], ["GT 5.0", "Coyote", 7500, "p"]]]
  ]},
  { n: "Vauxhall", m: [
    ["Corsa C", "2000-2006", 140, [["1.2", "Z12XE", 6500, "p"], ["1.4", "Z14XE", 6500, "p"], ["GSi 1.8", "Z18XE", 6500, "p"]]],
    ["Corsa D", "2006-2014", 140, [["1.2", "A12XER", 6500, "p"], ["VXR", "A16LER", 6500, "p"]]],
    ["Astra H", "2004-2010", 160, [["1.6", "Z16XER", 6500, "p"], ["VXR", "Z20LEH", 6500, "p"], ["1.9 CDTi", "Z19DTH", 4500, "d"]]],
    ["VX220", "2000-2005", 160, [["2.2", "Z22SE", 6500, "p"], ["Turbo", "Z20LET", 6500, "p"]]]
  ]},
  { n: "Toyota", m: [
    ["MR2 (SW20)", "1989-1999", 160, [["2.0", "3S-GE", 7000, "p"], ["Turbo", "3S-GTE", 7000, "p"]]],
    ["MR2 Roadster (ZZW30)", "1999-2007", 140, [["1.8", "1ZZ-FE", 6400, "p"]]],
    ["Celica (T230)", "1999-2006", 160, [["1.8 VVT-i", "1ZZ-FE", 6400, "p"], ["190", "2ZZ-GE", 8200, "p"]]],
    ["Supra (A80)", "1993-2002", 180, [["3.0", "2JZ-GE", 6800, "p"], ["Turbo", "2JZ-GTE", 6800, "p"]]],
    ["Supra (A90)", "2019-", 180, [["2.0", "B48B20", 6500, "p"], ["3.0", "B58B30", 7000, "p"]]],
    ["GT86", "2012-2021", 160, [["2.0", "FA20", 7400, "p"]]],
    ["GR Yaris", "2020-", 160, [["1.6 turbo", "G16E-GTS", 7000, "p"]]]
  ]},
  { n: "Honda", m: [
    ["Civic (EK)", "1995-2000", 140, [["1.4", "D14A", 6500, "p"], ["1.6 VTi", "B16A2", 8200, "p"], ["Type R (EK9)", "B16B", 8400, "p"]]],
    ["Civic Type R (EP3)", "2001-2005", 160, [["2.0", "K20A2", 8000, "p"]]],
    ["Civic Type R (FN2)", "2007-2011", 160, [["2.0", "K20Z4", 8000, "p"]]],
    ["Civic Type R (FK2/FK8)", "2015-2021", 180, [["2.0 turbo", "K20C1", 7000, "p"]]],
    ["Integra Type R (DC2)", "1995-2001", 160, [["1.8", "B18C", 8400, "p"]]],
    ["S2000", "1999-2009", 160, [["AP1 2.0", "F20C", 9000, "p"], ["AP2 2.2", "F22C1", 8000, "p"]]]
  ]},
  { n: "Nissan", m: [
    ["200SX (S14)", "1994-1999", 160, [["2.0 turbo", "SR20DET", 7500, "p"]]],
    ["Skyline GT-R (R33/R34)", "1995-2002", 180, [["2.6 twin turbo", "RB26DETT", 8000, "p"]]],
    ["350Z", "2003-2009", 160, [["3.5", "VQ35DE", 6600, "p"], ["3.5 (HR)", "VQ35HR", 7500, "p"]]],
    ["370Z", "2009-2020", 180, [["3.7", "VQ37VHR", 7500, "p"]]]
  ]},
  { n: "Mazda", m: [
    ["MX-5 (NA)", "1989-1998", 140, [["1.6", "B6-ZE", 7200, "p"], ["1.8", "BP-ZE", 7000, "p"]]],
    ["MX-5 (NB)", "1998-2005", 140, [["1.6", "B6-ZE", 7000, "p"], ["1.8", "BP-Z3", 7000, "p"]]],
    ["MX-5 (NC)", "2005-2015", 140, [["1.8", "L8", 7000, "p"], ["2.0", "LF", 7500, "p"]]],
    ["MX-5 (ND)", "2015-", 160, [["1.5", "P5-VP", 7500, "p"], ["2.0", "PE-VPS", 6800, "p"]]],
    ["RX-7 (FD)", "1992-2002", 180, [["1.3 twin turbo", "13B-REW", 8000, "p"]]],
    ["RX-8", "2003-2012", 160, [["231", "Renesis 13B-MSP", 9000, "p"], ["192", "Renesis 13B-MSP", 7500, "p"]]]
  ]},
  { n: "Mini", m: [
    ["Mini (R50/R53)", "2001-2006", 140, [["Cooper", "W10B16", 6500, "p"], ["Cooper S", "W11B16", 6750, "p"]]],
    ["Mini (R56)", "2006-2013", 140, [["Cooper", "N12B16", 6500, "p"], ["Cooper S", "N14B16", 6500, "p"], ["JCW", "N18B16", 6500, "p"]]],
    ["Mini (F56)", "2014-", 160, [["Cooper", "B38A15", 6500, "p"], ["Cooper S", "B48A20", 6500, "p"], ["JCW", "B48A20", 6500, "p"]]]
  ]},
  { n: "Porsche", m: [
    ["Boxster (986)", "1996-2004", 180, [["2.5", "M96.20", 6700, "p"], ["2.7", "M96.22", 7000, "p"], ["S 3.2", "M96.21", 7200, "p"]]],
    ["Boxster (987)", "2004-2012", 180, [["2.7", "M96.25", 7200, "p"], ["S 3.2", "M96.26", 7200, "p"]]],
    ["911 (996)", "1997-2005", 200, [["Carrera 3.4", "M96.01", 7200, "p"], ["Carrera 3.6", "M96.03", 7200, "p"]]]
  ]},
  { n: "Subaru", m: [
    ["Impreza (GC8)", "1992-2000", 160, [["Turbo 2.0", "EJ20", 7000, "p"]]],
    ["Impreza (GD)", "2000-2007", 160, [["WRX 2.0", "EJ205", 7000, "p"], ["STI 2.5", "EJ257", 7000, "p"]]]
  ]},
  { n: "Mitsubishi", m: [
    ["Lancer Evolution VI-IX", "1999-2007", 160, [["2.0 turbo", "4G63", 7000, "p"]]],
    ["Lancer Evolution X", "2007-2016", 160, [["2.0 turbo", "4B11", 7000, "p"]]]
  ]},
  { n: "Lotus", m: [
    ["Elise S1", "1996-2001", 140, [["1.8", "Rover K", 7000, "p"]]],
    ["Elise S2", "2001-2011", 160, [["1.8", "Toyota 2ZZ-GE", 8500, "p"]]]
  ]},
  { n: "Renault", m: [
    ["Clio 172/182", "2000-2005", 140, [["2.0", "F4R", 7200, "p"]]],
    ["Clio 197/200", "2006-2012", 160, [["2.0", "F4R", 7500, "p"]]],
    ["Megane RS (Mk3)", "2009-2016", 160, [["RS 250", "F4Rt", 6500, "p"], ["RS 265 Cup", "F4Rt", 6500, "p"], ["RS 275 Cup-S", "F4Rt", 6500, "p"], ["RS 275 Trophy / Trophy-R", "F4Rt", 6500, "p"]]],
    ["Megane RS (Mk4)", "2018-2023", 160, [["RS 280", "M5Pt", 6800, "p"], ["RS 300 Trophy", "M5Pt", 6800, "p"]]],
    ["Megane RS (Mk2)", "2004-2009", 140, [["RS 225 / R26", "F4Rt", 6500, "p"]]]
  ]},
  { n: "Peugeot", m: [
    ["205 GTI", "1984-1994", 140, [["1.6", "XU5J", 6500, "p"], ["1.9", "XU9JA", 6500, "p"]]],
    ["106 GTi", "1996-2003", 140, [["1.6 16v", "TU5J4", 7200, "p"]]]
  ]}
]

var NOT = "__not_listed__"            // the "Not listed: type it in" choice in each list

function brandOptions() {
    return brands.map(function (b) { return { k: b.n, n: b.n } }).concat([{ k: NOT, n: "Not listed: type it in" }])
}
function brand(name) { for (var i = 0; i < brands.length; ++i) if (brands[i].n === name) return brands[i]; return null }
function modelOptions(b) {
    var x = brand(b)
    return (x ? x.m.map(function (m) { return { k: m[0], n: m[0] + "  (" + m[1] + ")" } }) : []).concat([{ k: NOT, n: "Not listed: type it in" }])
}
function model(b, m) { var x = brand(b); if (!x) return null; for (var i = 0; i < x.m.length; ++i) if (x.m[i][0] === m) return x.m[i]; return null }
function engineOptions(b, m) {
    var x = model(b, m)
    return (x ? x[3].map(function (e) { return { k: e[0], n: e[0] + "  ·  " + e[1] + "  ·  " + e[2] + " rpm" } }) : []).concat([{ k: NOT, n: "Not listed: type it in" }])
}

function up(v, step) { return Math.ceil(v / step) * step }
// the gauge ranges for an engine: rev counter ends a little past the redline; speedometer from the model's class
function gaugesFor(redline, speedMph, fuel) {
    var spd = speedMph || 160
    return {
        rpm:       { min: 0, max: up(redline + 400, 500), danger: redline, unit: "rpm" },
        speed_mph: { min: 0, max: spd, unit: "mph" },
        speed_kmh: { min: 0, max: up(spd * 1.609344, 20), unit: "km/h" },
        coolant:   { min: 40, max: 130, danger: fuel === "d" ? 110 : 115, unit: "C" },
        oil:       { min: 40, max: 150, danger: 135, unit: "C" },
        fuel:      { min: 0, max: 100, low: 15, unit: "%" },
        volt:      { min: 9, max: 16, low: 11.5, unit: "V" },
        throttle:  { min: 0, max: 100, unit: "%" }
    }
}
// a draft car for the Car details page: { name, engine, redline_rpm, gauges }, or null when the engine is not listed
function carFor(b, m, e) {
    var x = model(b, m)
    if (!x) return null
    for (var i = 0; i < x[3].length; ++i) {
        var en = x[3][i]
        if (en[0] === e)
            return { name: b + " " + m + " " + en[0], engine: en[1], redline_rpm: en[2], gauges: gaugesFor(en[2], x[2], en[3]) }
    }
    return null
}
