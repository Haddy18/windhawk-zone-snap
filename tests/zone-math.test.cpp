// Tests for the mod's layout selection and zone geometry.
//
// The mod source is included in the same translation unit so that
// ParseLayoutSpec and ComputeZones can be called without exporting them from
// the DLL. Compiled and run with Windhawk's clang, outside Windhawk:
//
//   powershell -NoProfile -ExecutionPolicy Bypass -File tools\run-tests.ps1

#include <cstdio>
#include <map>
#include <string>
#include <windhawk_api.h>

// The WH_EDITING stubs don't retain settings or local storage. Simulate only
// those calls here so a reload exercises the mod's real persistence code.
namespace {
std::map<std::wstring, std::wstring> settings, savedLayouts, picker;
std::map<std::wstring, int> savedInts;
int sharedIndex = 0;
bool sharedMode = false;

int& IntValue(PCWSTR key) {
    return wcscmp(key, L"activeLayout") == 0 ? sharedIndex : savedInts[key];
}

size_t ReadSaved(PCWSTR key, PWSTR buffer, size_t size) {
    auto it = savedLayouts.find(key);
    if (it == savedLayouts.end())
        return 0;
    const auto& value = it->second;
    if (value.size() >= size)
        return 0;
    return wcscpy_s(buffer, size, value.c_str()) == 0 ? value.size() : 0;
}
}  // namespace

#define Wh_GetStringSetting(key) settings[key].c_str()
#define Wh_GetIntSetting(key) (wcscmp(key, L"sharedLayout") == 0 ? (int)sharedMode : 0)
#define Wh_GetIntValue(key, fallback) IntValue(key)
#define Wh_SetIntValue(key, value) (IntValue(key) = (value), TRUE)
#define Wh_GetStringValue ReadSaved
#define Wh_SetStringValue(key, value) (savedLayouts[key] = (value), TRUE)
#define Wh_ClearDynamicSelectOptions(path) picker.clear()
#define Wh_SetDynamicSelectOption(path, id, label) picker[id] = (label)
#include "../zone-snap.wh.cpp"
#undef Wh_GetStringSetting
#undef Wh_GetIntSetting
#undef Wh_GetIntValue
#undef Wh_SetIntValue
#undef Wh_GetStringValue
#undef Wh_SetStringValue
#undef Wh_ClearDynamicSelectOptions
#undef Wh_SetDynamicSelectOption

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

void TestIndependentMonitors() {
    g_monitors = {{(HMONITOR)1, {L"edid-1-a", L"__?_path-a", L"A"}},
                  {(HMONITOR)2, {L"edid-1-b", L"__?_path-b", L"B"}},
                  {(HMONITOR)3, {L"edid-1-c", L"__?_path-c", L"C"}}};
    auto layout = [](int n) -> LayoutState& {
        return LayoutsFor((HMONITOR)(intptr_t)n);
    };
    settings[L"layouts"] = L"cols:2; rows:2; grid:2x2";
    sharedIndex = 1;
    LoadSettings();
    LoadLayouts();
    Check(layout(1).active == 1 && layout(2).active == 1,
          "existing global choice seeds new monitors");
    layout(1).Cycle(1);
    layout(2).Cycle(-1);
    Check(layout(1).Current().spec == L"grid:2x2" &&
              layout(2).Current().spec == L"cols:2" &&
              layout(3).Current().spec == L"rows:2" && sharedIndex == 1,
          "three monitors have independent active layouts");
    settings[L"layouts"] = L"grid:2x2; rows:2; cols:2";
    LoadSettings();
    LoadLayouts();
    Check(layout(1).active == 0 && layout(2).active == 2,
          "reload follows the saved layout after reordering");
    layout(1).Cycle(-1);
    layout(2).Cycle(1);
    Check(layout(1).active == 2 && layout(2).active == 0,
          "previous and next wrap independently");

    settings[L"monitorLayouts[0].monitor"] = L" edid-1-A ";
    settings[L"monitorLayouts[0].layouts"] = L"cols:70,30; rows:3";
    settings[L"monitorLayouts[1].monitor"] = L"edid-1-b";
    settings[L"monitorLayouts[1].layouts"] = L"cols:4";
    settings[L"monitorLayouts[2].monitor"] = L"edid-1-c";
    settings[L"monitorLayouts[2].layouts"] = L"invalid";
    LoadSettings();
    LoadLayouts();
    Check(layout(1).Current().spec == L"cols:70,30" &&
              layout(2).Current().spec == L"cols:4" &&
              layout(3).Current().spec == L"rows:2",
          "overrides match normalized hardware IDs and ignore invalid lists");
    layout(1).Cycle(1);
    g_monitorLayouts.clear();
    g_monitors[(HMONITOR)7] = g_monitors.at((HMONITOR)1);
    Check(layout(7).Current().spec == L"rows:3",
          "a replaced monitor handle recovers the device's choice");
    g_monitors.erase((HMONITOR)7);

    sharedMode = true;
    LoadSettings();
    LoadLayouts();
    layout(3).Cycle(1);
    Check(layout(1).active == 2 && layout(2).active == 2 && sharedIndex == 2,
          "shared mode still writes the original global selection");
    sharedMode = false;
    LoadSettings();
    LoadLayouts();
    Check(layout(1).Current().spec == L"rows:3",
          "shared mode leaves independent choices intact");

    settings.clear();
    settings[L"layouts"] = L"invalid";
    sharedIndex = 99;
    LoadSettings();
    LoadLayouts();
    Check(layout(1).active == 0 && layout(1).Current().spec == L"grid:2x2",
          "invalid list and stale selection use the safe fallback");
}

Panel TestPanel(const char* serial, BYTE product) {
    BYTE edid[128] = {0, 255, 255, 255, 255, 255, 255, 0, 0x12, 0x34};
    edid[10] = product;
    edid[12] = edid[13] = edid[14] = edid[15] = 1;
    edid[54 + 3] = 0xfc;
    memcpy(edid + 54 + 5, "Example 27\n  ", 13);
    edid[90 + 3] = 0xff;
    memcpy(edid + 90 + 5, serial, strlen(serial));
    for (int i = 0; i < 127; ++i)
        edid[127] -= edid[i];
    return ParseEdid(edid, sizeof(edid));
}

void TestMonitorIdentity() {
    auto a = TestPanel("AB1234\n ", 1);
    auto b = TestPanel("AB1235", 1);
    auto replugged = TestPanel("AB1234", 2);
    Check(a.model == L"Example 27" && a.serial == L"AB1234" &&
              !a.id.empty() && a.id != b.id && a.id == replugged.id,
          "text serial distinguishes identical models across input changes");
    auto left = DescribeMonitor(a, L"path-a", {-1920, 0, 0, 1080}, false);
    auto right = DescribeMonitor(a, L"path-a", {1920, 80, 3840, 1160}, false);
    auto primary = DescribeMonitor(a, L"path-c", {0, 0, 2560, 1440}, true);
    Check(left.id == right.id && left.label == right.label &&
              left.details == right.details && left.id == primary.id &&
              left.details != primary.details,
          "position, resolution and primary status do not change identity");
    BYTE bad[128]{};
    Check(ParseEdid(bad, 127).id.empty() && ParseEdid(bad, 128).id.empty() &&
              TestPanel("", 1).id.empty() && TestPanel("0000", 1).id.empty(),
          "missing or invalid identification does not create a shared id");

    settings.clear();
    savedLayouts.clear();
    sharedIndex = 0;
    settings[L"layouts"] = L"cols:2";
    settings[L"monitorLayouts[0].monitor"] = a.id;
    settings[L"monitorLayouts[0].layouts"] = L"cols:3; rows:2";
    settings[L"monitorLayouts[1].monitor"] = L"__?_path-b";
    settings[L"monitorLayouts[1].layouts"] = L"grid:2x2";
    savedLayouts[L"activeLayout.path-a"] = L"rows:2";
    g_monitors = {{(HMONITOR)1, {a.id, L"path-a", L"Left"}},
                  {(HMONITOR)2, {b.id, L"__?_path-b", L"Primary"}}};
    ResolveMonitorIds(g_monitors);
    LoadSettings();
    LoadLayouts();
    Check(LayoutsFor((HMONITOR)1).Current().spec == L"rows:2" &&
              savedLayouts[L"activeLayout." + a.id] == L"rows:2" &&
              LayoutsFor((HMONITOR)2).Current().spec == L"grid:2x2",
          "path-based selections migrate and interface-path rules still match");
    g_monitors = {{(HMONITOR)2, {replugged.id, L"path-c", L"Right"}},
                  {(HMONITOR)1, {b.id, L"__?_path-b", L"Left"}}};
    ResolveMonitorIds(g_monitors);
    g_monitorLayouts.clear();
    auto& moved = LayoutsFor((HMONITOR)2);
    Check(moved.Current().spec == L"rows:2" && moved.layouts.size() == 2 &&
              LayoutsFor((HMONITOR)1).Current().spec == L"grid:2x2",
          "rules and selection follow a panel across renumbering and port changes");
    moved.Cycle(1);
    LoadLayouts();
    Check(LayoutsFor((HMONITOR)2).Current().spec == L"cols:3",
          "subsequent choices persist under the physical id");

    g_monitors = {{(HMONITOR)1, {a.id, L"path-1", L"Panel"}},
                  {(HMONITOR)2, {a.id, L"path-2", L"Panel"}},
                  {(HMONITOR)3, {L"", L"path-3", L"Panel"}}};
    ResolveMonitorIds(g_monitors);
    Check(g_monitors.at((HMONITOR)1).id == L"path-1" &&
              g_monitors.at((HMONITOR)2).id == L"path-2" &&
              g_monitors.at((HMONITOR)3).id == L"path-3" &&
              g_monitors.at((HMONITOR)1).label != g_monitors.at((HMONITOR)2).label,
          "missing and duplicate serials fall back to distinct device paths");
    g_monitors = {{(HMONITOR)3, {a.id, L"path-2", L"Panel"}}};
    ResolveMonitorIds(g_monitors);
    Check(g_monitors.at((HMONITOR)3).id == L"path-2",
          "unplugging a duplicate does not change the remaining panel's id");
    savedInts.clear();
    g_monitors = {{(HMONITOR)1, {a.id, L"path-1", L"Panel #1234"}},
                  {(HMONITOR)2, {b.id, L"path-2", L"Panel #1234"}}};
    ResolveMonitorIds(g_monitors);
    Check(g_monitors.at((HMONITOR)1).id == a.id &&
              g_monitors.at((HMONITOR)2).id == b.id &&
              g_monitors.at((HMONITOR)1).label != g_monitors.at((HMONITOR)2).label,
          "similar serial suffixes still produce distinct picker entries");
}

void TestDisconnectedMonitors() {
    settings.clear();
    savedLayouts.clear();
    sharedIndex = 0;
    auto panel = TestPanel("AB1234", 1);
    settings[L"layouts"] = L"grid:2x2; cols:3";
    settings[L"monitorLayouts[0].monitor"] = panel.id;
    settings[L"monitorLayouts[0].layouts"] = L"cols:2; rows:2";
    settings[L"monitorLayouts[1].monitor"] = L"DISPLAY5";
    settings[L"monitorLayouts[1].layouts"] = L"rows:6";
    settings[L"monitorLayouts[2].monitor"] = L"\\\\.\\DISPLAY7";
    settings[L"monitorLayouts[2].layouts"] = L"rows:7";
    LoadSettings();
    LoadLayouts();
    g_monitors = {{(HMONITOR)1, DescribeMonitor(panel, L"path", {0, 0, 800, 600}, true)},
                  {(HMONITOR)2, {L"", L"", L"Unknown"}}};
    ResolveMonitorIds(g_monitors);
    PublishMonitorOptions();
    Check(g_settings.monitorLayouts.size() == 1 && picker.size() == 1 &&
              picker.at(panel.id).find(L"Primary") != std::wstring::npos,
          "numbered display names and unidentified screens are not picker IDs");
    LayoutsFor((HMONITOR)1).Cycle(1);
    auto before = savedLayouts;
    LayoutsFor((HMONITOR)2).Cycle(1);
    Check(sharedIndex == 0 && savedLayouts == before &&
              LayoutsFor((HMONITOR)2).Current().spec == L"cols:3",
          "unidentified screens cannot overwrite saved choices");

    g_monitors.clear();
    picker.clear();
    LoadSettings();
    LoadLayouts();
    PublishMonitorOptions();
    Check(picker.size() == 1 &&
              picker.at(panel.id) == L"Example 27  #1234  (Disconnected)" &&
              savedLayouts == before,
          "saved rule, name and selection survive a restart while unplugged");
    g_monitors = {{(HMONITOR)5, DescribeMonitor(panel, L"new-path",
                                                {-900, 0, 0, 700}, false)}};
    ResolveMonitorIds(g_monitors);
    PublishMonitorOptions();
    Check(picker.size() == 1 && picker.at(panel.id) == L"Example 27  #1234  900 x 700" &&
              LayoutsFor((HMONITOR)5).Current().spec == L"rows:2",
          "reconnecting restores the saved selection and refreshes the same option");
    settings.clear();
    g_monitors.clear();
    LoadSettings();
    PublishMonitorOptions();
    Check(picker.empty(), "removing an offline rule removes its picker entry");
}

}  // namespace

int main(int argc, char** argv) {
    if (argc >= 2 && strcmp(argv[1], "--monitors") == 0) {
        for (int i = 2; i < argc; ++i) {
            std::string id = argv[i];
            g_settings.monitorLayouts[std::wstring(id.begin(), id.end())] = L"";
        }
        RefreshMonitors();
        for (const auto& [id, label] : picker)
            wprintf(L"%ls (%ls)\n", label.c_str(),
                    id.starts_with(L"edid-") ? L"serial" : L"device path");
        return picker.empty() ? 1 : 0;
    }
    TestParsing();
    TestGeometryEqual();
    TestGeometryGaps();
    TestGeometryWeights();
    TestTooSmall();
    TestZoneHitTest();
    TestIndependentMonitors();
    TestMonitorIdentity();
    TestDisconnectedMonitors();

    if (g_failures) {
        printf("%d failure(s)\n", g_failures);
        return 1;
    }
    printf("all good\n");
    return 0;
}
