// Prueba de la logica del mod (layouts y geometria de zonas).
//
// Incluye el fuente del mod en la misma unidad de traduccion para poder
// llamar a ParseLayoutSpec y ComputeZones sin exponerlas en la DLL. Compila
// y se ejecuta con MSVC, fuera de Windhawk:
//
//   powershell -NoProfile -ExecutionPolicy Bypass -File tools\run-tests.ps1

#include "../zone-snap.wh.cpp"

#include <cstdio>

namespace {

int g_failures = 0;

void Check(bool condition, const char* what) {
    if (!condition) {
        g_failures++;
        printf("FALLO: %s\n", what);
    }
}

void CheckRect(const RECT& rect, int left, int top, int right, int bottom,
               const char* what) {
    bool ok = rect.left == left && rect.top == top && rect.right == right &&
              rect.bottom == bottom;
    if (!ok) {
        g_failures++;
        printf("FALLO: %s -> (%ld,%ld,%ld,%ld), se esperaba (%d,%d,%d,%d)\n",
               what, rect.left, rect.top, rect.right, rect.bottom, left, top,
               right, bottom);
    }
}

Layout ParseOk(const wchar_t* spec) {
    Layout layout;
    bool ok = ParseLayoutSpec(spec, &layout);
    Check(ok, "el layout deberia ser valido");
    return layout;
}

void TestParsing() {
    Layout l = ParseOk(L"[Doble] cols:50,50");
    Check(l.name == L"Doble", "el nombre entre corchetes se lee");
    Check(l.cols.size() == 2 && l.rows.size() == 1, "cols:50,50 -> 2x1");
    Check(l.cols[0] == 0.5 && l.cols[1] == 0.5, "cols:50,50 reparte a mitades");
    Check(l.rows[0] == 1.0, "la fila unica ocupa todo el alto");

    l = ParseOk(L"grid:3x2");
    Check(l.cols.size() == 3 && l.rows.size() == 2, "grid:3x2 -> 3x2");
    Check(l.name == L"3x2", "sin nombre, se usa el spec");

    l = ParseOk(L"cols:3");
    Check(l.cols.size() == 3, "un numero suelto son N columnas iguales");

    l = ParseOk(L"rows:70,30");
    Check(l.rows[0] == 0.7 && l.rows[1] == 0.3, "rows:70,30 se normaliza");
    Check(l.cols.size() == 1, "rows deja una sola columna");

    l = ParseOk(L"cols:1,2");
    Check(l.cols[0] > 0.33 && l.cols[0] < 0.34, "cols:1,2 se trata como pesos");

    Layout bad;
    Check(!ParseLayoutSpec(L"cols:abc", &bad), "cols:abc se rechaza");
    Check(!ParseLayoutSpec(L"grid:0x2", &bad), "grid:0x2 se rechaza");
    Check(!ParseLayoutSpec(L"disposicion", &bad), "un spec desconocido se rechaza");
    Check(!ParseLayoutSpec(L"", &bad), "un spec vacio se rechaza");
}

void TestGeometryEqual() {
    g_settings.gap = 0;
    g_settings.outerGap = 0;
    RECT work = {0, 0, 1000, 800};
    std::vector<RECT> zones = ComputeZones(ParseOk(L"grid:2x2"), work);
    Check(zones.size() == 4, "2x2 son 4 zonas");
    CheckRect(zones[0], 0, 0, 500, 400, "zona 0 arriba-izquierda");
    CheckRect(zones[1], 500, 0, 1000, 400, "zona 1 arriba-derecha");
    CheckRect(zones[2], 0, 400, 500, 800, "zona 2 abajo-izquierda");
    CheckRect(zones[3], 500, 400, 1000, 800, "zona 3 abajo-derecha");
}

void TestGeometryGaps() {
    g_settings.gap = 10;
    g_settings.outerGap = 20;
    RECT work = {0, 0, 1000, 800};
    std::vector<RECT> zones = ComputeZones(ParseOk(L"cols:50,50"), work);
    Check(zones.size() == 2, "cols:50,50 son 2 zonas");
    // Area util: 20..980 x 20..780, mitad en x=500, hueco de 10 (5 por lado).
    CheckRect(zones[0], 20, 20, 495, 780, "columna izquierda con huecos");
    CheckRect(zones[1], 505, 20, 980, 780, "columna derecha con huecos");
}

void TestGeometryWeights() {
    g_settings.gap = 0;
    g_settings.outerGap = 0;
    RECT work = {100, 50, 1100, 650};  // no empieza en 0
    std::vector<RECT> zones = ComputeZones(ParseOk(L"cols:70,30"), work);
    Check(zones.size() == 2, "cols:70,30 son 2 zonas");
    CheckRect(zones[0], 100, 50, 800, 650, "70% del ancho");
    CheckRect(zones[1], 800, 50, 1100, 650, "30% del ancho");
}

void TestTooSmall() {
    g_settings.gap = 8;
    g_settings.outerGap = 8;
    RECT work = {0, 0, 100, 100};
    std::vector<RECT> zones = ComputeZones(ParseOk(L"grid:2x2"), work);
    Check(zones.empty(), "un area enana no genera zonas");
}

void TestZoneHitTest() {
    g_settings.gap = 0;
    g_settings.outerGap = 0;
    RECT work = {0, 0, 1000, 800};
    std::vector<RECT> zones = ComputeZones(ParseOk(L"grid:2x2"), work);
    POINT insideRightBottom = {750, 600};
    POINT outside = {2000, 2000};
    Check(ZoneAtPoint(zones, insideRightBottom) == 3, "hit-test zona 3");
    Check(ZoneAtPoint(zones, outside) == -1, "fuera de todo devuelve -1");
}

}  // namespace

int main() {
    TestParsing();
    TestGeometryEqual();
    TestGeometryGaps();
    TestGeometryWeights();
    TestTooSmall();
    TestZoneHitTest();

    if (g_failures) {
        printf("%d fallo(s)\n", g_failures);
        return 1;
    }
    printf("todo correcto\n");
    return 0;
}
