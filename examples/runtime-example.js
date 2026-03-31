launcher.runtime.onError(function (error) {
    if (error.code === "unsupported_operation") {
        launcher.system.playAlertSound();
    }
});

launcher.hotkey.register("option+shift+left", function () {
    try {
        const win = launcher.window.focusedWindow();
        if (win) {
            win.moveOneScreenWest();
        }
    } catch (error) {
        // Unified handling already ran in launcher.runtime.onError.
    }
});

launcher.hotkey.register("option+shift+right", function () {
    try {
        const win = launcher.window.focusedWindow();
        if (win) {
            win.moveOneScreenEast();
        }
    } catch (error) {
        // Unified handling already ran in launcher.runtime.onError.
    }
});

launcher.hotkey.register("option+shift+up", function () {
    try {
        const win = launcher.window.focusedWindow();
        if (win) {
            win.moveOneScreenNorth();
        }
    } catch (error) {
        // Unified handling already ran in launcher.runtime.onError.
    }
});

launcher.hotkey.register("option+shift+down", function () {
    try {
        const win = launcher.window.focusedWindow();
        if (win) {
            win.moveOneScreenSouth();
        }
    } catch (error) {
        // Unified handling already ran in launcher.runtime.onError.
    }
});

launcher.hotkey.register("option+shift+m", function () {
    try {
        const win = launcher.window.focusedWindow();
        if (win) {
            win.toggleMaximize();
        }
    } catch (error) {
        // Unified handling already ran in launcher.runtime.onError.
    }
});
