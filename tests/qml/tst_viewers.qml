import QtQuick 2.15
import QtTest 1.2

// Both viewers are the template their qs-*.nix script writes at runtime.
TestCase {
    id: testCase
    name: "Viewers"
    when: windowShown

    function openWindow(file) {
        const comp = Qt.createComponent(Qt.resolvedUrl("../qml/" + file));
        if (comp.status !== Component.Ready) fail(file + ": " + comp.errorString());
        const win = comp.createObject(null);
        verify(win !== null, file + ": window created");
        return win;
    }

    function loads(file) {
        const win = openWindow(file);
        tryVerify(function() { return win.width > 0 && win.height > 0; }, 3000,
                  file + ": window shown");
        win.destroy();
    }

    function stepsThroughMatches(file) {
        const win = openWindow(file);
        // Let the window finish its own file loads before overriding content.
        wait(300);
        win.htmlContent = "";
        win.fileContent = "alpha beta alpha gamma alpha";

        win.searchQuery = "alpha";
        win.updateSearch();
        compare(win.searchCount, 3, file + ": three matches");
        compare(win.currentMatchIndex, 0, file + ": starts on the first match");

        win.gotoNextMatch();
        compare(win.currentMatchIndex, 1, file);
        win.gotoNextMatch();
        compare(win.currentMatchIndex, 2, file);
        win.gotoNextMatch();
        compare(win.currentMatchIndex, 0, file + ": stepping forward wraps");

        win.gotoPrevMatch();
        compare(win.currentMatchIndex, 2, file + ": stepping back wraps");

        win.searchQuery = "";
        win.updateSearch();
        compare(win.searchCount, 0, file + ": clearing the query clears the matches");
        compare(win.currentMatchIndex, 0, file);

        win.destroy();
    }

    function test_01_windowsOpen() {
        loads("cheatsheets.qml");
        loads("docs.qml");
    }

    function test_02_steppingThroughMatches() {
        stepsThroughMatches("cheatsheets.qml");
        stepsThroughMatches("docs.qml");
    }
}
