// Tests for the mod's layout and zone geometry.
//
// The mod source is included in the same translation unit so that
// ParseLayoutSpec and ComputeZones can be called without exporting them from
// the DLL. Compiled and run with MSVC, outside Windhawk:
//
//   powershell -NoProfile -ExecutionPolicy Bypass -File tools\run-tests.ps1

#include "../zone-snap.wh.cpp"

#include <cstdio>

namespace {

int g_failures = 0;

void Check(bool condition, const char* what) {
    if (!condition) {
        g_failures++;
        printf("FAIL: %s\n", what);
    }
}

void CheckRect(const RECT& rect,
               int left,
               int top,
               int right,
               int bottom,
               const char* what) {
    bool ok = rect.left == left && rect.top == top && rect.right == right &&
              rect.bottom == bottom;
    if (!ok) {
        g_failures++;
        printf("FAIL: %s -> (%ld,%ld,%ld,%ld), expected (%d,%d,%d,%d)\n", what,
               rect.left, rect.top, rect.right, rect.bottom, left, top, right,
               bottom);
    }
}

Layout ParseOk(const wchar_t* spec) {
    Layout layout;
    bool ok = ParseLayoutSpec(spec, &layout);
    Check(ok, "the layout should be valid");
    return layout;
}

void TestParsing() {
    Layout l = ParseOk(L"[Double] cols:50,50");
    Check(l.name == L"Double", "the name in brackets is read");
    Check(l.cols.size() == 2 && l.rows.size() == 1, "cols:50,50 -> 2x1");
    Check(l.cols[0] == 0.5 && l.cols[1] == 0.5, "cols:50,50 splits in halves");
    Check(l.rows[0] == 1.0, "the single row takes the full height");

    l = ParseOk(L"grid:3x2");
    Check(l.cols.size() == 3 && l.rows.size() == 2, "grid:3x2 -> 3x2");
    Check(l.name == L"3x2", "without a name, the spec is used");

    l = ParseOk(L"cols:3");
    Check(l.cols.size() == 3, "a bare number means N equal columns");

    l = ParseOk(L"rows:70,30");
    Check(l.rows[0] == 0.7 && l.rows[1] == 0.3, "rows:70,30 is normalized");
    Check(l.cols.size() == 1, "rows leaves a single column");

    l = ParseOk(L"cols:1,2");
    Check(l.cols[0] > 0.33 && l.cols[0] < 0.34, "cols:1,2 is read as weights");

    Layout bad;
    Check(!ParseLayoutSpec(L"cols:abc", &bad), "cols:abc is rejected");
    Check(!ParseLayoutSpec(L"grid:0x2", &bad), "grid:0x2 is rejected");
    Check(!ParseLayoutSpec(L"layout", &bad), "an unknown spec is rejected");
    Check(!ParseLayoutSpec(L"", &bad), "an empty spec is rejected");
}

void TestGeometryEqual() {
    g_settings.gap = 0;
    g_settings.outerGap = 0;
    RECT work = {0, 0, 1000, 800};
    std::vector<RECT> zones = ComputeZones(ParseOk(L"grid:2x2"), work);
    Check(zones.size() == 4, "2x2 is 4 zones");
    CheckRect(zones[0], 0, 0, 500, 400, "zone 0 top-left");
    CheckRect(zones[1], 500, 0, 1000, 400, "zone 1 top-right");
    CheckRect(zones[2], 0, 400, 500, 800, "zone 2 bottom-left");
    CheckRect(zones[3], 500, 400, 1000, 800, "zone 3 bottom-right");
}

void TestGeometryGaps() {
    g_settings.gap = 10;
    g_settings.outerGap = 20;
    RECT work = {0, 0, 1000, 800};
    std::vector<RECT> zones = ComputeZones(ParseOk(L"cols:50,50"), work);
    Check(zones.size() == 2, "cols:50,50 is 2 zones");
    // Work area: 20..980 x 20..780, split at x=500, gap of 10 (5 each side).
    CheckRect(zones[0], 20, 20, 495, 780, "left column with gaps");
    CheckRect(zones[1], 505, 20, 980, 780, "right column with gaps");
}

void TestGeometryWeights() {
    g_settings.gap = 0;
    g_settings.outerGap = 0;
    RECT work = {100, 50, 1100, 650};  // not starting at 0
    std::vector<RECT> zones = ComputeZones(ParseOk(L"cols:70,30"), work);
    Check(zones.size() == 2, "cols:70,30 is 2 zones");
    CheckRect(zones[0], 100, 50, 800, 650, "70% of the width");
    CheckRect(zones[1], 800, 50, 1100, 650, "30% of the width");
}

void TestTooSmall() {
    g_settings.gap = 8;
    g_settings.outerGap = 8;
    RECT work = {0, 0, 100, 100};
    std::vector<RECT> zones = ComputeZones(ParseOk(L"grid:2x2"), work);
    Check(zones.empty(), "a tiny area yields no zones");
}

void TestZoneHitTest() {
    g_settings.gap = 0;
    g_settings.outerGap = 0;
    RECT work = {0, 0, 1000, 800};
    std::vector<RECT> zones = ComputeZones(ParseOk(L"grid:2x2"), work);
    POINT insideRightBottom = {750, 600};
    POINT outside = {2000, 2000};
    Check(ZoneAtPoint(zones, insideRightBottom) == 3, "hit-test zone 3");
    Check(ZoneAtPoint(zones, outside) == -1, "outside every zone gives -1");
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
        printf("%d failure(s)\n", g_failures);
        return 1;
    }
    printf("all good\n");
    return 0;
}
