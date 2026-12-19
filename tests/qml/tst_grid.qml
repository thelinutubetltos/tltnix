import QtQuick 2.15
import QtTest 1.2

// Both pickers are the template their qs-*.nix script writes at runtime.
TestCase {
    id: testCase
    name: "WallpaperPicker"
    when: windowShown

    function collect(root, pred, acc) {
        if (!root) return acc;
        if (pred(root)) acc.push(root);
        const kids = root.children || [];
        for (let i = 0; i < kids.length; ++i) collect(kids[i], pred, acc);
        return acc;
    }

    function findGrid(win) {
        const grid = collect(win.contentItem, function(o) {
            return typeof o.cellWidth === "number"
                && typeof o.positionViewAtIndex === "function";
        }, [])[0];
        verify(grid !== undefined, "grid view found");
        return grid;
    }

    function openWindow(file) {
        const comp = Qt.createComponent(Qt.resolvedUrl("../qml/" + file));
        if (comp.status !== Component.Ready) fail(file + ": " + comp.errorString());
        const win = comp.createObject(null);
        verify(win !== null, file + ": window created");
        return win;
    }

    function navigatesGrid(file) {
        const win = openWindow(file);
        const grid = findGrid(win);
        compare(grid.count, 60, file + ": model populated");
        compare(grid.currentIndex, -1, file + ": nothing is highlighted on open");
        tryVerify(function() { return grid.height > 0 && grid.cellHeight > 0; }, 3000,
                  file + ": grid sized");

        const cols = win.gridCols();
        verify(cols > 1, file + ": columns: " + cols);

        // A full step from "no highlight" lands on the first cell, then the
        // arrows move one cell or one row at a time.
        win.moveSelection(1);
        compare(grid.currentIndex, 0, file);
        win.moveSelection(1);
        compare(grid.currentIndex, 1, file);
        win.moveSelection(-1);
        compare(grid.currentIndex, 0, file);
        win.moveSelection(cols);
        compare(grid.currentIndex, cols, file + ": one row down");

        for (let i = 0; i < 3; ++i) win.moveSelection(cols);
        verify(grid.contentY > 0, file + ": grid scrolled, contentY=" + grid.contentY);

        win.moveSelection(-1000);
        compare(grid.currentIndex, 0, file);
        compare(grid.contentY, 0, file);
        win.moveSelection(1000);
        compare(grid.currentIndex, 59, file);
        verify(grid.contentY > 0, file + ": scrolled to the last cell");

        const page = win.pageStep();
        compare(page, Math.max(1, (Math.max(1, Math.floor(grid.height / grid.cellHeight)) - 1)
                                  * win.gridCols()), file + ": page step");

        grid.currentIndex = -1;
        compare(win.selectCurrent(), false, file + ": nothing selected, nothing picked");
        compare(win.selectedImageLine(), "", file + ": no highlight, no line to print");
        win.moveSelection(1);
        compare(win.selectedImageLine(), "SELECT:" + grid.model.get(0).path,
                file + ": Enter would print the highlighted cell");
        compare(win.formatSelection("/tmp/wall.png"), "SELECT:/tmp/wall.png", file);
        grid.currentIndex = -1;

        win.moveSelection(5);
        compare(grid.currentIndex, 0, file);
        win.populateModel(win.filterImages(""));
        compare(grid.currentIndex, -1, file + ": refilter drops the highlight");

        win.destroy();
    }

    function test_01_wallpapers() {
        navigatesGrid("wallpapers.qml");
    }

    function test_02_videoWallpapers() {
        navigatesGrid("vid.qml");
    }
}
